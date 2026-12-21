import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  createPresignedR2Url,
  deleteR2Object,
  inspectR2Object,
  isAllowedR2Bucket,
  r2ConfigForBucket,
  readR2MediaConfig,
  resolveTargetBucketForPurpose,
} from "../_shared/r2_media_storage.ts";

type MediaPurpose =
  | "profile_avatar"
  | "profile_gallery"
  | "profile_cover"
  | "community_post"
  | "reel"
  | "story"
  | "chat_attachment"
  | "voice_intro"
  | "verification";

interface PurposeRule {
  maxBytes: number;
  mimeTypes: ReadonlySet<string>;
}

const imageTypes = new Set(["image/jpeg", "image/png", "image/webp"]);
const videoTypes = new Set([
  "video/mp4",
  "video/quicktime",
  "video/x-m4v",
]);
const audioTypes = new Set([
  "audio/mp4",
  "audio/aac",
  "audio/mpeg",
  "audio/wav",
  "audio/ogg",
]);
const purposeRules: Record<MediaPurpose, PurposeRule> = {
  profile_avatar: { maxBytes: 10 * 1024 * 1024, mimeTypes: imageTypes },
  profile_gallery: { maxBytes: 10 * 1024 * 1024, mimeTypes: imageTypes },
  profile_cover: { maxBytes: 10 * 1024 * 1024, mimeTypes: imageTypes },
  community_post: {
    maxBytes: 10 * 1024 * 1024,
    mimeTypes: new Set([...imageTypes, ...videoTypes]),
  },
  reel: { maxBytes: 250 * 1024 * 1024, mimeTypes: videoTypes },
  story: {
    maxBytes: 10 * 1024 * 1024,
    mimeTypes: new Set([...imageTypes, ...videoTypes]),
  },
  chat_attachment: {
    maxBytes: 25 * 1024 * 1024,
    mimeTypes: new Set([
      ...imageTypes,
      ...videoTypes,
      ...audioTypes,
      "application/pdf",
    ]),
  },
  voice_intro: { maxBytes: 10 * 1024 * 1024, mimeTypes: audioTypes },
  verification: {
    maxBytes: 50 * 1024 * 1024,
    mimeTypes: new Set([...imageTypes, ...videoTypes]),
  },
};

const corsHeaders = {
  "Access-Control-Allow-Headers":
    "authorization, apikey, x-client-info, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

function jsonResponse(
  status: number,
  body: Record<string, unknown>,
  origin: string | null,
): Response {
  const allowedOrigins = (Deno.env.get("R2_MEDIA_ALLOWED_ORIGINS") ?? "")
    .split(",")
    .map((value) => value.trim())
    .filter(Boolean);
  const headers = new Headers(corsHeaders);
  if (origin && allowedOrigins.includes(origin)) {
    headers.set("Access-Control-Allow-Origin", origin);
  }
  headers.set("Content-Type", "application/json");
  return new Response(JSON.stringify(body), { status, headers });
}

function asRecord(value: unknown): Record<string, unknown> | null {
  if (value === null || typeof value !== "object" || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, unknown>;
}

function mediaReference(ownerId: string, mediaId: string): string {
  return `r2://${ownerId}/${mediaId}`;
}

function fileExtension(contentType: string): string {
  switch (contentType) {
    case "image/jpeg":
      return "jpg";
    case "image/png":
      return "png";
    case "image/webp":
      return "webp";
    case "video/mp4":
      return "mp4";
    case "video/quicktime":
      return "mov";
    case "video/x-m4v":
      return "m4v";
    case "audio/mp4":
      return "m4a";
    case "audio/aac":
      return "aac";
    case "audio/mpeg":
      return "mp3";
    case "audio/wav":
      return "wav";
    case "audio/ogg":
      return "ogg";
    case "application/pdf":
      return "pdf";
    default:
      throw new Error("unsupported_content_type");
  }
}

function requiredString(
  body: Record<string, unknown>,
  name: string,
): string {
  const value = body[name];
  if (typeof value !== "string" || value.trim().length === 0) {
    throw new Error(`invalid_${name}`);
  }
  return value.trim();
}

function isUuid(value: string): boolean {
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
    .test(value);
}

const safeErrorMessages = new Set([
  "unsupported_content_type",
  "unsupported_media_purpose",
  "private_bucket_not_configured",
  "invalid_bucket_name",
  "invalid_json_body",
  "media_asset_lookup_failed",
  "media_asset_delete_state_failed",
  "voice_intro_eligibility_check_failed",
  "media_asset_insert_failed",
  "media_asset_retry_failed",
  "media_asset_complete_failed",
  "invalid_media_cleanup_failed",
  "media_access_check_failed",
  "conversation_lookup_failed",
  "chat_media_cleanup_lookup_failed",
  "chat_media_asset_lookup_failed",
  "chat_media_reference_lookup_failed",
  "chat_media_asset_update_failed",
  "chat_media_cleanup_update_failed",
]);

function safeErrorCode(error: unknown): string {
  if (!(error instanceof Error)) return "unknown";
  if (safeErrorMessages.has(error.message)) return error.message;
  if (/^invalid_[A-Za-z0-9_]{1,60}$/.test(error.message)) return error.message;
  const r2Status = /^r2_(head|signature_read|delete)_failed_([1-5][0-9]{2})$/.exec(
    error.message,
  );
  if (r2Status) return `r2_${r2Status[1]}_failed_${r2Status[2]}`;
  return error.name;
}

serve(async (request) => {
  const origin = request.headers.get("Origin");
  if (request.method === "OPTIONS") {
    const response = new Response(null, { status: 204, headers: corsHeaders });
    const allowedOrigins = (Deno.env.get("R2_MEDIA_ALLOWED_ORIGINS") ?? "")
      .split(",")
      .map((value) => value.trim())
      .filter(Boolean);
    if (origin && allowedOrigins.includes(origin)) {
      response.headers.set("Access-Control-Allow-Origin", origin);
    }
    return response;
  }
  if (request.method !== "POST") {
    return jsonResponse(405, { error: "Method not allowed" }, origin);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const r2Config = readR2MediaConfig((name) => Deno.env.get(name));
  if (!supabaseUrl || !anonKey || !serviceRoleKey || !r2Config) {
    const missing = [
      ["SUPABASE_URL", supabaseUrl],
      ["SUPABASE_ANON_KEY", anonKey],
      ["SUPABASE_SERVICE_ROLE_KEY", serviceRoleKey],
      ["R2_ACCOUNT_ID", Deno.env.get("R2_ACCOUNT_ID")],
      ["R2_ACCESS_KEY_ID", Deno.env.get("R2_ACCESS_KEY_ID")],
      ["R2_SECRET_ACCESS_KEY", Deno.env.get("R2_SECRET_ACCESS_KEY")],
      ["R2_BUCKET_NAME", Deno.env.get("R2_BUCKET_NAME")],
    ].filter(([, value]) => !value).map(([name]) => name);
    console.error(JSON.stringify({ event: "r2_media_configuration_missing", missing }));
    return jsonResponse(503, { error: "R2 media service is not configured" }, origin);
  }

  let body: Record<string, unknown>;
  try {
    const parsedBody = asRecord(await request.json());
    if (!parsedBody) throw new Error("invalid_json_body");
    body = parsedBody;
  } catch {
    return jsonResponse(400, { error: "Invalid request body" }, origin);
  }

  const authorization = request.headers.get("Authorization");
  const token = authorization?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) {
    return jsonResponse(401, { error: "Authentication required" }, origin);
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  if (token === serviceRoleKey && body.action === "delete-user") {
    const userId = body.userId;
    if (typeof userId !== "string" || !isUuid(userId)) {
      return jsonResponse(400, { error: "Invalid user id" }, origin);
    }
    try {
      for (;;) {
        const { data: assets, error } = await adminClient
          .from("media_assets")
          .select("id,object_key,bucket_name")
          .eq("owner_id", userId)
          .neq("status", "deleted")
          .range(0, 99);
        if (error) throw new Error("media_asset_lookup_failed");
        if (!assets?.length) break;

        for (const asset of assets) {
          await deleteR2Object(
            r2ConfigForBucket(r2Config, asset.bucket_name),
            asset.object_key,
          );
        }
        const ids = assets.map((asset) => asset.id);
        const { error: updateError } = await adminClient
          .from("media_assets")
          .update({ status: "deleted", updated_at: new Date().toISOString() })
          .in("id", ids);
        if (updateError) throw new Error("media_asset_delete_state_failed");
      }
      return jsonResponse(200, { success: true }, origin);
    } catch (error) {
      console.error(JSON.stringify({
        event: "r2_account_media_cleanup_failed",
        errorCode: safeErrorCode(error),
      }));
      return jsonResponse(503, { error: "R2 media cleanup failed" }, origin);
    }
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    auth: { autoRefreshToken: false, persistSession: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
  const { data: userData, error: authError } = await userClient.auth.getUser(token);
  if (authError || !userData.user) {
    return jsonResponse(401, { error: "Invalid or expired session" }, origin);
  }
  const userId = userData.user.id;

  try {
    switch (body.action) {
      case "init-upload": {
        const purpose = body.purpose;
        const contentType = body.contentType;
        const byteSize = body.byteSize;
        const idempotencyKey = body.idempotencyKey;
        if (
          typeof purpose !== "string" ||
          !Object.prototype.hasOwnProperty.call(purposeRules, purpose) ||
          typeof contentType !== "string" ||
          typeof byteSize !== "number" ||
          !Number.isSafeInteger(byteSize) ||
          typeof idempotencyKey !== "string" ||
          !isUuid(idempotencyKey)
        ) {
          return jsonResponse(400, { error: "Invalid upload metadata" }, origin);
        }
        const typedPurpose = purpose as MediaPurpose;
        const rule = purposeRules[typedPurpose];
        if (
          byteSize <= 0 ||
          byteSize > rule.maxBytes ||
          !rule.mimeTypes.has(contentType)
        ) {
          return jsonResponse(415, { error: "Unsupported media type or size" }, origin);
        }

        if (typedPurpose === "voice_intro") {
          const { data: canUpload, error: eligibilityError } = await userClient.rpc(
            "vyom_can_upload_voice_intro_v1",
          );
          if (eligibilityError) throw new Error("voice_intro_eligibility_check_failed");
          if (canUpload !== true) {
            return jsonResponse(403, { error: "Voice intro upload is not available" }, origin);
          }
        }

        let { data: asset, error: lookupError } = await adminClient
          .from("media_assets")
          .select("id,owner_id,purpose,object_key,bucket_name,content_type,byte_size,status")
          .eq("owner_id", userId)
          .eq("idempotency_key", idempotencyKey)
          .maybeSingle();
        if (lookupError) throw new Error("media_asset_lookup_failed");

        if (!asset) {
          const mediaId = idempotencyKey;
          const extension = fileExtension(contentType);
          const objectKey =
            `users/${userId}/${typedPurpose}/${mediaId}.${extension}`;
          let targetBucket: string;
          try {
            targetBucket = resolveTargetBucketForPurpose(r2Config, typedPurpose);
          } catch (error) {
            if (
              error instanceof Error &&
              error.message === "private_bucket_not_configured"
            ) {
              return jsonResponse(
                503,
                { error: "Private R2 media bucket is not configured" },
                origin,
              );
            }
            throw error;
          }
          const { data: createdAsset, error: insertError } = await adminClient
            .from("media_assets")
            .insert({
              id: mediaId,
              owner_id: userId,
              purpose: typedPurpose,
              object_key: objectKey,
              bucket_name: targetBucket,
              content_type: contentType,
              byte_size: byteSize,
              idempotency_key: idempotencyKey,
              status: "pending",
            })
            .select(
              "id,owner_id,purpose,object_key,bucket_name,content_type,byte_size,status",
            )
            .single();
          if (insertError) {
            if (insertError.code === "23505") {
              const retry = await adminClient
                .from("media_assets")
                .select(
                  "id,owner_id,purpose,object_key,bucket_name,content_type,byte_size,status",
                )
                .eq("owner_id", userId)
                .eq("idempotency_key", idempotencyKey)
                .maybeSingle();
              if (retry.error || !retry.data) {
                throw new Error("media_asset_insert_failed");
              }
              asset = retry.data;
            } else {
              throw new Error("media_asset_insert_failed");
            }
          } else {
            asset = createdAsset;
          }
        }

        if (
          asset.owner_id !== userId ||
          asset.purpose !== typedPurpose ||
          asset.content_type !== contentType ||
          Number(asset.byte_size) !== byteSize ||
          asset.status === "deleted"
        ) {
          return jsonResponse(409, { error: "Upload retry does not match" }, origin);
        }

        const assetR2Config = r2ConfigForBucket(r2Config, asset.bucket_name);
        const reference = mediaReference(userId, asset.id);
        if (asset.status === "ready") {
          const readyObject = await inspectR2Object(
            assetR2Config,
            asset.object_key,
            contentType,
          );
          if (
            readyObject &&
            readyObject.byteSize === byteSize &&
            readyObject.contentType === contentType &&
            readyObject.signatureValid
          ) {
            return jsonResponse(200, {
              reference,
              mediaId: asset.id,
              alreadyUploaded: true,
            }, origin);
          }
          const { error: resetError } = await adminClient
            .from("media_assets")
            .update({ status: "pending", updated_at: new Date().toISOString() })
            .eq("id", asset.id)
            .eq("owner_id", userId);
          if (resetError) throw new Error("media_asset_retry_failed");
          asset.status = "pending";
        }

        const existingObject = await inspectR2Object(
          assetR2Config,
          asset.object_key,
          contentType,
        );
        if (
          existingObject &&
          existingObject.byteSize === byteSize &&
          existingObject.contentType === contentType &&
          existingObject.signatureValid
        ) {
          const { error: updateError } = await adminClient
            .from("media_assets")
            .update({ status: "ready", updated_at: new Date().toISOString() })
            .eq("id", asset.id)
            .eq("owner_id", userId);
          if (updateError) throw new Error("media_asset_complete_failed");
          return jsonResponse(200, {
            reference,
            mediaId: asset.id,
            alreadyUploaded: true,
          }, origin);
        }

        const uploadUrl = await createPresignedR2Url(assetR2Config, {
          key: asset.object_key,
          method: "PUT",
          expiresInSeconds: 300,
          contentType,
        });
        return jsonResponse(200, {
          reference,
          mediaId: asset.id,
          uploadUrl,
          alreadyUploaded: false,
        }, origin);
      }

      case "complete-upload": {
        const mediaId = requiredString(body, "mediaId");
        if (!isUuid(mediaId)) {
          return jsonResponse(400, { error: "Invalid media id" }, origin);
        }
        const { data: asset, error: lookupError } = await adminClient
          .from("media_assets")
          .select("id,owner_id,object_key,bucket_name,content_type,byte_size,status")
          .eq("id", mediaId)
          .eq("owner_id", userId)
          .maybeSingle();
        if (lookupError) throw new Error("media_asset_lookup_failed");
        if (!asset || asset.status === "deleted") {
          return jsonResponse(404, { error: "Media upload not found" }, origin);
        }
        const assetR2Config = r2ConfigForBucket(r2Config, asset.bucket_name);
        const object = await inspectR2Object(
          assetR2Config,
          asset.object_key,
          asset.content_type,
        );
        if (!object) {
          return jsonResponse(409, { error: "R2 upload is not present" }, origin);
        }
        if (
          object.byteSize !== Number(asset.byte_size) ||
          object.contentType !== asset.content_type ||
          !object.signatureValid
        ) {
          await deleteR2Object(assetR2Config, asset.object_key);
          const { error: updateError } = await adminClient
            .from("media_assets")
            .update({ status: "deleted", updated_at: new Date().toISOString() })
            .eq("id", mediaId);
          if (updateError) throw new Error("invalid_media_cleanup_failed");
          return jsonResponse(422, { error: "Uploaded media failed validation" }, origin);
        }
        const { error: updateError } = await adminClient
          .from("media_assets")
          .update({ status: "ready", updated_at: new Date().toISOString() })
          .eq("id", mediaId)
          .eq("owner_id", userId);
        if (updateError) throw new Error("media_asset_complete_failed");
        return jsonResponse(200, {
          reference: mediaReference(userId, mediaId),
          mediaId,
          ready: true,
        }, origin);
      }

      case "sign-read": {
        const mediaId = requiredString(body, "mediaId");
        if (!isUuid(mediaId)) {
          return jsonResponse(400, { error: "Invalid media id" }, origin);
        }
        const { data: asset, error: lookupError } = await adminClient
          .from("media_assets")
          .select("owner_id,purpose,object_key,bucket_name,status")
          .eq("id", mediaId)
          .maybeSingle();
        if (lookupError) throw new Error("media_asset_lookup_failed");
        if (!asset || asset.status !== "ready") {
          return jsonResponse(404, { error: "Media not found" }, origin);
        }
        const accessRpc = asset.purpose === "voice_intro"
          ? "vyom_can_read_voice_intro_v1"
          : asset.purpose === "community_post"
          ? "vyom_can_read_community_post_media_v1"
          : "vyom_can_read_media_asset_v1";
        const { data: canRead, error: accessError } = await userClient.rpc(
          accessRpc,
          { p_media_id: mediaId },
        );
        if (accessError) throw new Error("media_access_check_failed");
        if (canRead !== true) {
          return jsonResponse(403, { error: "Media access denied" }, origin);
        }
        const url = await createPresignedR2Url(
          r2ConfigForBucket(r2Config, asset.bucket_name),
          {
            key: asset.object_key,
            method: "GET",
            expiresInSeconds: 60,
          },
        );
        return jsonResponse(200, { url }, origin);
      }

      case "cleanup-chat-media": {
        const conversationId = requiredString(body, "conversationId");
        if (!isUuid(conversationId)) {
          return jsonResponse(400, { error: "Invalid conversation id" }, origin);
        }
        const { data: conversation, error: conversationError } = await adminClient
          .from("conversations")
          .select("id,participant_a,participant_b")
          .eq("id", conversationId)
          .maybeSingle();
        if (conversationError) throw new Error("conversation_lookup_failed");
        if (
          !conversation ||
          (conversation.participant_a !== userId &&
            conversation.participant_b !== userId)
        ) {
          return jsonResponse(403, { error: "Conversation access denied" }, origin);
        }

        const { data: queuedAssets, error: queueError } = await adminClient
          .from("chat_media_cleanup_queue")
          .select("media_id")
          .eq("conversation_id", conversationId)
          .eq("status", "pending")
          .order("requested_at");
        if (queueError) throw new Error("chat_media_cleanup_lookup_failed");

        let processed = 0;
        let pending = 0;
        for (const queuedAsset of queuedAssets ?? []) {
          const { data: asset, error: assetError } = await adminClient
            .from("media_assets")
            .select("id,owner_id,object_key,bucket_name,status")
            .eq("id", queuedAsset.media_id)
            .eq("purpose", "chat_attachment")
            .maybeSingle();
          if (assetError || !asset) {
            throw new Error("chat_media_asset_lookup_failed");
          }
          const reference = mediaReference(asset.owner_id, asset.id);
          const { count: remainingReferences, error: referenceError } =
            await adminClient
              .from("messages")
              .select("id", { count: "exact", head: true })
              .ilike("content", `%${reference}%`);
          if (referenceError) {
            throw new Error("chat_media_reference_lookup_failed");
          }
          if ((remainingReferences ?? 0) > 0) {
            pending++;
            continue;
          }
          if (asset.status !== "deleted") {
            await deleteR2Object(
              r2ConfigForBucket(r2Config, asset.bucket_name),
              asset.object_key,
            );
            const { error: mediaUpdateError } = await adminClient
              .from("media_assets")
              .update({
                status: "deleted",
                updated_at: new Date().toISOString(),
              })
              .eq("id", asset.id);
            if (mediaUpdateError) {
              throw new Error("chat_media_asset_update_failed");
            }
          }
          const { error: queueUpdateError } = await adminClient
            .from("chat_media_cleanup_queue")
            .update({
              status: "completed",
              completed_at: new Date().toISOString(),
            })
            .eq("media_id", asset.id)
            .eq("conversation_id", conversationId);
          if (queueUpdateError) {
            throw new Error("chat_media_cleanup_update_failed");
          }
          processed++;
        }

        return jsonResponse(
          200,
          { success: true, processed, pending },
          origin,
        );
      }

      case "delete": {
        const mediaId = requiredString(body, "mediaId");
        if (!isUuid(mediaId)) {
          return jsonResponse(400, { error: "Invalid media id" }, origin);
        }
        const { data: asset, error: lookupError } = await adminClient
          .from("media_assets")
          .select("id,object_key,bucket_name,status")
          .eq("id", mediaId)
          .eq("owner_id", userId)
          .maybeSingle();
        if (lookupError) throw new Error("media_asset_lookup_failed");
        if (!asset) return jsonResponse(200, { success: true }, origin);
        if (asset.status !== "deleted") {
          await deleteR2Object(
            r2ConfigForBucket(r2Config, asset.bucket_name),
            asset.object_key,
          );
          const { error: updateError } = await adminClient
            .from("media_assets")
            .update({ status: "deleted", updated_at: new Date().toISOString() })
            .eq("id", mediaId)
            .eq("owner_id", userId);
          if (updateError) throw new Error("media_asset_delete_state_failed");
        }
        return jsonResponse(200, { success: true }, origin);
      }

      default:
        if (body.action === "delete-keys") {
          const { data: roleRow } = await adminClient
            .from("admin_role_assignments")
            .select("role")
            .eq("user_id", userId)
            .eq("role", "SUPER_ADMIN")
            .maybeSingle();
          if (!roleRow) {
            return jsonResponse(403, { error: "SUPER_ADMIN required" }, origin);
          }
          const keys = Array.isArray(body.objectKeys)
            ? [...new Set(
              body.objectKeys
                .filter(
                  (k): k is string =>
                    typeof k === "string" &&
                    k.trim().length > 0 &&
                    !k.includes("..") &&
                    k.includes("/") &&
                    !k.startsWith("/") &&
                    !k.includes("\\"),
                )
                .map((k) => k.trim()),
            )]
            : [];
          if (keys.length === 0) {
            return jsonResponse(400, { error: "objectKeys required" }, origin);
          }
          const requestedBucket = typeof body.bucketName === "string"
            ? body.bucketName.trim()
            : null;
          if (requestedBucket && !isAllowedR2Bucket(r2Config, requestedBucket)) {
            return jsonResponse(400, { error: "Invalid bucket name" }, origin);
          }
          let deletedCount = 0;
          let registryUpdatedCount = 0;
          for (const key of keys) {
            const { data: matchingAssets, error: lookupError } = await adminClient
              .from("media_assets")
              .select("id,bucket_name")
              .eq("object_key", key)
              .neq("status", "deleted");
            if (lookupError) throw new Error("media_asset_lookup_failed");
            const targetBucket = requestedBucket ??
              matchingAssets?.[0]?.bucket_name ??
              r2Config.bucketName;
            await deleteR2Object(r2ConfigForBucket(r2Config, targetBucket), key);
            deletedCount++;
            if (matchingAssets?.length) {
              const ids = matchingAssets.map((asset) => asset.id);
              const { error: updateError } = await adminClient
                .from("media_assets")
                .update({
                  status: "deleted",
                  updated_at: new Date().toISOString(),
                })
                .in("id", ids)
                .eq("object_key", key);
              if (updateError) {
                throw new Error("media_asset_delete_state_failed");
              }
              registryUpdatedCount += ids.length;
            }
          }
          return jsonResponse(
            200,
            { success: true, deletedCount, registryUpdatedCount },
            origin,
          );
        }
        if (body.action === "admin-sign-read") {
          const { data: roleRow } = await adminClient
            .from("admin_role_assignments")
            .select("role")
            .eq("user_id", userId)
            .in("role", ["SUPER_ADMIN", "ADMIN"])
            .limit(1)
            .maybeSingle();
          if (!roleRow) {
            return jsonResponse(403, { error: "Admin access required" }, origin);
          }
          const mediaId = requiredString(body, "mediaId");
          if (!isUuid(mediaId)) {
            return jsonResponse(400, { error: "Invalid media id" }, origin);
          }
          const { data: asset, error: lookupError } = await adminClient
            .from("media_assets")
            .select("object_key,bucket_name,status")
            .eq("id", mediaId)
            .maybeSingle();
          if (lookupError) throw new Error("media_asset_lookup_failed");
          if (!asset || asset.status !== "ready") {
            return jsonResponse(404, { error: "Media not found" }, origin);
          }
          const url = await createPresignedR2Url(
            r2ConfigForBucket(r2Config, asset.bucket_name),
            {
              key: asset.object_key,
              method: "GET",
              expiresInSeconds: 60,
            },
          );
          return jsonResponse(200, { url }, origin);
        }
        return jsonResponse(400, { error: "Unsupported media action" }, origin);
    }
  } catch (error) {
    console.error(JSON.stringify({
      event: "r2_media_request_failed",
      action: typeof body.action === "string" ? body.action : "unknown",
      errorCode: safeErrorCode(error),
    }));
    return jsonResponse(503, { error: "R2 media request failed" }, origin);
  }
});
