#!/usr/bin/env node
/**
 * VYOM Safe R2 Private Media Migration Script (Idempotent, Dry-Run by Default)
 *
 * Usage:
 *   node supabase/scripts/migrate_r2_private_media.mjs --dry-run
 *   node supabase/scripts/migrate_r2_private_media.mjs --execute
 *
 * Required environment variables:
 *   SUPABASE_URL
 *   SUPABASE_SERVICE_ROLE_KEY
 *   R2_ACCOUNT_ID
 *   R2_ACCESS_KEY_ID
 *   R2_SECRET_ACCESS_KEY
 *   R2_BUCKET_NAME (old bucket, e.g. vyom)
 *   R2_PRIVATE_BUCKET_NAME (new bucket, e.g. vyom-private-media)
 *
 * Safety guarantees:
 *   - Never deletes any object from the old bucket.
 *   - Never migrates records with status = 'deleted'.
 *   - Never modifies database records during --dry-run.
 *   - Only updates public.media_assets.bucket_name after destination HEAD, size,
 *     content-type, and magic-byte signature verification succeed.
 */

import crypto from "node:crypto";

const executeMode = process.argv.includes("--execute");
const dryRun = !executeMode;

function requireEnv(name) {
  const val = process.env[name]?.trim();
  if (!val) {
    throw new Error(`Missing required environment variable: ${name}`);
  }
  return val;
}

function sha256Hex(data) {
  return crypto.createHash("sha256").update(data).digest("hex");
}

function hmacSha256(key, data) {
  return crypto.createHmac("sha256", key).update(data).digest();
}

function signAwsRequest({
  accountId,
  accessKeyId,
  secretAccessKey,
  method,
  bucket,
  key,
  headers = {},
  payload = Buffer.alloc(0),
}) {
  const host = `${accountId}.r2.cloudflarestorage.com`;
  const encodedKey = key.split("/").map(encodeURIComponent).join("/");
  const canonicalUri = `/${encodeURIComponent(bucket)}/${encodedKey}`;
  const now = new Date();
  const amzDate = now.toISOString().replace(/[:-]|\.\d{3}/g, "");
  const dateStamp = amzDate.slice(0, 8);
  const payloadHash = sha256Hex(payload);

  const normalizedHeaders = {
    host,
    "x-amz-content-sha256": payloadHash,
    "x-amz-date": amzDate,
    ...Object.fromEntries(
      Object.entries(headers).map(([k, v]) => [k.toLowerCase(), String(v).trim()]),
    ),
  };

  const sortedKeys = Object.keys(normalizedHeaders).sort();
  const canonicalHeaders = sortedKeys
    .map((k) => `${k}:${normalizedHeaders[k]}\n`)
    .join("");
  const signedHeaders = sortedKeys.join(";");

  const canonicalRequest = [
    method,
    canonicalUri,
    "",
    canonicalHeaders,
    signedHeaders,
    payloadHash,
  ].join("\n");

  const scope = `${dateStamp}/auto/s3/aws4_request`;
  const stringToSign = [
    "AWS4-HMAC-SHA256",
    amzDate,
    scope,
    sha256Hex(canonicalRequest),
  ].join("\n");

  const kDate = hmacSha256(`AWS4${secretAccessKey}`, dateStamp);
  const kRegion = hmacSha256(kDate, "auto");
  const kService = hmacSha256(kRegion, "s3");
  const kSigning = hmacSha256(kService, "aws4_request");
  const signature = crypto
    .createHmac("sha256", kSigning)
    .update(stringToSign)
    .digest("hex");

  const authorization =
    `AWS4-HMAC-SHA256 Credential=${accessKeyId}/${scope}, SignedHeaders=${signedHeaders}, Signature=${signature}`;

  return {
    url: `https://${host}${canonicalUri}`,
    headers: {
      ...normalizedHeaders,
      authorization,
    },
  };
}

function matchesSignature(bytes, contentType) {
  const ascii = (offset, value) =>
    bytes.length >= offset + value.length &&
    [...value].every((ch, idx) => bytes[offset + idx] === ch.charCodeAt(0));
  const startsWith = (prefix) =>
    bytes.length >= prefix.length &&
    prefix.every((b, idx) => bytes[idx] === b);

  switch (contentType) {
    case "image/jpeg":
      return startsWith([0xff, 0xd8, 0xff]);
    case "image/png":
      return startsWith([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
    case "image/webp":
      return ascii(0, "RIFF") && ascii(8, "WEBP");
    case "video/mp4":
    case "video/quicktime":
    case "video/x-m4v":
    case "audio/mp4":
      return ascii(4, "ftyp");
    case "audio/wav":
      return ascii(0, "RIFF") && ascii(8, "WAVE");
    case "audio/ogg":
      return ascii(0, "OggS");
    case "application/pdf":
      return ascii(0, "%PDF-");
    case "audio/aac":
      return bytes.length >= 2 && bytes[0] === 0xff && (bytes[1] & 0xf6) === 0xf0;
    case "audio/mpeg":
      return ascii(0, "ID3") ||
        (bytes.length >= 2 && bytes[0] === 0xff && (bytes[1] & 0xe0) === 0xe0);
    default:
      return false;
  }
}

async function r2Fetch(r2, { method, bucket, key, headers, payload }) {
  const signed = signAwsRequest({ ...r2, method, bucket, key, headers, payload });
  return fetch(signed.url, {
    method,
    headers: signed.headers,
    body: payload && payload.length > 0 ? payload : undefined,
  });
}

async function main() {
  const supabaseUrl = requireEnv("SUPABASE_URL");
  const serviceKey = requireEnv("SUPABASE_SERVICE_ROLE_KEY");
  const r2 = {
    accountId: requireEnv("R2_ACCOUNT_ID"),
    accessKeyId: requireEnv("R2_ACCESS_KEY_ID"),
    secretAccessKey: requireEnv("R2_SECRET_ACCESS_KEY"),
  };
  const oldBucket = requireEnv("R2_BUCKET_NAME");
  const newBucket = requireEnv("R2_PRIVATE_BUCKET_NAME");

  if (oldBucket === newBucket) {
    throw new Error("R2_PRIVATE_BUCKET_NAME must differ from R2_BUCKET_NAME.");
  }

  console.log(
    `Mode: ${dryRun ? "DRY-RUN (no writes)" : "EXECUTE"} | ${oldBucket} -> ${newBucket}`,
  );

  const listRes = await fetch(
    `${supabaseUrl}/rest/v1/media_assets?select=id,owner_id,purpose,object_key,bucket_name,content_type,byte_size,status&order=created_at.asc`,
    {
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
      },
    },
  );
  if (!listRes.ok) {
    throw new Error(`Failed to fetch media_assets: HTTP ${listRes.status}`);
  }
  const assets = await listRes.json();
  const report = [];

  for (const asset of assets) {
    if (asset.status === "deleted") {
      report.push({
        mediaId: asset.id,
        status: "skipped_deleted",
        objectKey: asset.object_key,
      });
      continue;
    }

    const headOld = await r2Fetch(r2, {
      method: "HEAD",
      bucket: oldBucket,
      key: asset.object_key,
    });
    if (headOld.status === 404) {
      report.push({
        mediaId: asset.id,
        status: "unresolved_missing_in_source",
        oldKey: asset.object_key,
      });
      continue;
    }
    if (!headOld.ok) {
      throw new Error(`Source HEAD failed for ${asset.id}: HTTP ${headOld.status}`);
    }

    const oldLen = Number(headOld.headers.get("content-length"));
    const oldCt = headOld.headers.get("content-type");
    if (oldLen !== Number(asset.byte_size) || oldCt !== asset.content_type) {
      report.push({
        mediaId: asset.id,
        status: "mismatch_in_source",
        oldLen,
        expectedLen: asset.byte_size,
        oldCt,
        expectedCt: asset.content_type,
      });
      continue;
    }

    if (dryRun) {
      report.push({
        mediaId: asset.id,
        status: "eligible_dry_run",
        oldBucket,
        newBucket,
        oldKey: asset.object_key,
        newKey: asset.object_key,
        byteSize: oldLen,
        contentType: oldCt,
      });
      continue;
    }

    const getOld = await r2Fetch(r2, {
      method: "GET",
      bucket: oldBucket,
      key: asset.object_key,
    });
    if (!getOld.ok) {
      throw new Error(`Source GET failed for ${asset.id}: HTTP ${getOld.status}`);
    }
    const bytes = Buffer.from(await getOld.arrayBuffer());
    if (!matchesSignature(bytes, asset.content_type)) {
      throw new Error(`Signature validation failed for ${asset.id}`);
    }

    const putNew = await r2Fetch(r2, {
      method: "PUT",
      bucket: newBucket,
      key: asset.object_key,
      headers: { "content-type": asset.content_type },
      payload: bytes,
    });
    if (!putNew.ok) {
      throw new Error(`Destination PUT failed for ${asset.id}: HTTP ${putNew.status}`);
    }

    const headNew = await r2Fetch(r2, {
      method: "HEAD",
      bucket: newBucket,
      key: asset.object_key,
    });
    if (!headNew.ok) {
      throw new Error(`Destination HEAD failed for ${asset.id}: HTTP ${headNew.status}`);
    }
    const newLen = Number(headNew.headers.get("content-length"));
    const newCt = headNew.headers.get("content-type");
    if (newLen !== Number(asset.byte_size) || newCt !== asset.content_type) {
      throw new Error(`Destination verification mismatch for ${asset.id}`);
    }

    const patchRes = await fetch(
      `${supabaseUrl}/rest/v1/media_assets?id=eq.${encodeURIComponent(asset.id)}`,
      {
        method: "PATCH",
        headers: {
          apikey: serviceKey,
          Authorization: `Bearer ${serviceKey}`,
          "Content-Type": "application/json",
          Prefer: "return=minimal",
        },
        body: JSON.stringify({
          bucket_name: newBucket,
          updated_at: new Date().toISOString(),
        }),
      },
    );
    if (!patchRes.ok) {
      throw new Error(`DB bucket_name update failed for ${asset.id}: HTTP ${patchRes.status}`);
    }

    report.push({
      mediaId: asset.id,
      status: "migrated_and_verified",
      oldBucket,
      newBucket,
      oldKey: asset.object_key,
      newKey: asset.object_key,
      byteSize: newLen,
      contentType: newCt,
    });
  }

  console.log(JSON.stringify({ dryRun, total: assets.length, report }, null, 2));
}

main().catch((err) => {
  console.error("Migration script failed:", err.message);
  process.exit(1);
});
