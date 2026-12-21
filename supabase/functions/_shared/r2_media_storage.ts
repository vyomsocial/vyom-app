import { AwsClient } from "https://esm.sh/aws4fetch@1.0.20";

export interface R2MediaConfig {
  accountId: string;
  accessKeyId: string;
  secretAccessKey: string;
  bucketName: string;
  privateBucketName: string | null;
}

const PRIVATE_MEDIA_PURPOSES = new Set([
  "profile_avatar",
  "profile_gallery",
  "profile_cover",
  "community_post",
  "reel",
  "story",
  "chat_attachment",
  "voice_intro",
  "verification",
]);

export function readR2MediaConfig(
  env: (name: string) => string | undefined,
): R2MediaConfig | null {
  const accountId = env("R2_ACCOUNT_ID")?.trim();
  const accessKeyId = env("R2_ACCESS_KEY_ID")?.trim();
  const secretAccessKey = env("R2_SECRET_ACCESS_KEY")?.trim();
  const bucketName = env("R2_BUCKET_NAME")?.trim();
  const rawPrivateBucket = env("R2_PRIVATE_BUCKET_NAME")?.trim();
  const privateBucketName = rawPrivateBucket && rawPrivateBucket.length > 0
    ? rawPrivateBucket
    : null;
  if (!accountId || !accessKeyId || !secretAccessKey || !bucketName) {
    return null;
  }
  return { accountId, accessKeyId, secretAccessKey, bucketName, privateBucketName };
}

export function getAllowedR2Buckets(config: R2MediaConfig): ReadonlySet<string> {
  const allowed = new Set<string>([config.bucketName]);
  if (config.privateBucketName) {
    allowed.add(config.privateBucketName);
  }
  return allowed;
}

export function isAllowedR2Bucket(
  config: R2MediaConfig,
  bucketName: string,
): boolean {
  return getAllowedR2Buckets(config).has(bucketName.trim());
}

export function resolveTargetBucketForPurpose(
  config: R2MediaConfig,
  purpose: string,
): string {
  if (PRIVATE_MEDIA_PURPOSES.has(purpose)) {
    if (!config.privateBucketName) {
      throw new Error("private_bucket_not_configured");
    }
    return config.privateBucketName;
  }
  throw new Error("unsupported_media_purpose");
}

export function r2ConfigForBucket(
  config: R2MediaConfig,
  bucketName?: string | null,
): R2MediaConfig {
  const resolved = bucketName?.trim();
  if (!resolved || resolved === config.bucketName) {
    return config;
  }
  if (!isAllowedR2Bucket(config, resolved)) {
    throw new Error("invalid_bucket_name");
  }
  return { ...config, bucketName: resolved };
}

function createAwsClient(config: R2MediaConfig): AwsClient {
  return new AwsClient({
    service: "s3",
    region: "auto",
    accessKeyId: config.accessKeyId,
    secretAccessKey: config.secretAccessKey,
  });
}

function objectUrl(config: R2MediaConfig, key: string): URL {
  const encodedKey = key.split("/").map(encodeURIComponent).join("/");
  return new URL(
    `https://${config.accountId}.r2.cloudflarestorage.com/${
      encodeURIComponent(config.bucketName)
    }/${encodedKey}`,
  );
}

export async function createPresignedR2Url(
  config: R2MediaConfig,
  input: {
    key: string;
    method: "GET" | "PUT";
    expiresInSeconds: number;
    contentType?: string;
  },
): Promise<string> {
  const url = objectUrl(config, input.key);
  url.searchParams.set("X-Amz-Expires", String(input.expiresInSeconds));
  const headers = input.contentType
    ? { "Content-Type": input.contentType }
    : undefined;
  const signed = await createAwsClient(config).sign(
    new Request(url, { method: input.method, headers }),
    { aws: { signQuery: true, allHeaders: Boolean(headers) } },
  );
  return signed.url.toString();
}

export async function inspectR2Object(
  config: R2MediaConfig,
  key: string,
  expectedContentType: string,
): Promise<{
  byteSize: number;
  contentType: string | null;
  signatureValid: boolean;
} | null> {
  const signed = await createAwsClient(config).sign(
    new Request(objectUrl(config, key), { method: "HEAD" }),
  );
  const response = await fetch(signed);
  if (response.status === 404) return null;
  if (!response.ok) {
    throw new Error(`r2_head_failed_${response.status}`);
  }
  const rawByteSize = response.headers.get("content-length");
  const byteSize = Number(rawByteSize);
  if (!Number.isSafeInteger(byteSize) || byteSize <= 0) {
    throw new Error("r2_invalid_content_length");
  }
  const rangeUrl = objectUrl(config, key);
  const rangeRequest = new Request(rangeUrl, {
    method: "GET",
    headers: { Range: "bytes=0-15" },
  });
  const signedRangeRequest = await createAwsClient(config).sign(rangeRequest, {
    aws: { allHeaders: true },
  });
  const rangeResponse = await fetch(signedRangeRequest);
  if (!rangeResponse.ok) {
    throw new Error(`r2_signature_read_failed_${rangeResponse.status}`);
  }
  const prefix = new Uint8Array(await rangeResponse.arrayBuffer());
  return {
    byteSize,
    contentType: response.headers.get("content-type"),
    signatureValid: matchesSignature(prefix, expectedContentType),
  };
}

function matchesSignature(bytes: Uint8Array, contentType: string): boolean {
  const ascii = (offset: number, value: string): boolean =>
    bytes.length >= offset + value.length &&
    [...value].every((character, index) =>
      bytes[offset + index] === character.charCodeAt(0)
    );
  const startsWith = (prefix: number[]): boolean =>
    bytes.length >= prefix.length &&
    prefix.every((byte, index) => bytes[index] === byte);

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
      return bytes.length >= 2 &&
        bytes[0] === 0xff &&
        (bytes[1] & 0xf6) === 0xf0;
    case "audio/mpeg":
      return ascii(0, "ID3") ||
        (bytes.length >= 2 &&
          bytes[0] === 0xff &&
          (bytes[1] & 0xe0) === 0xe0);
    default:
      return false;
  }
}

export async function deleteR2Object(
  config: R2MediaConfig,
  key: string,
): Promise<void> {
  const signed = await createAwsClient(config).sign(
    new Request(objectUrl(config, key), { method: "DELETE" }),
  );
  const response = await fetch(signed);
  if (!response.ok) {
    throw new Error(`r2_delete_failed_${response.status}`);
  }
}
