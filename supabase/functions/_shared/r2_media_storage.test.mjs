import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";

const storageTs = fs.readFileSync(
  path.resolve("supabase/functions/_shared/r2_media_storage.ts"),
  "utf8",
);
const r2MediaTs = fs.readFileSync(
  path.resolve("supabase/functions/r2-media/index.ts"),
  "utf8",
);

test("r2_media_storage does not silently fall back to public bucket for privateBucketName", () => {
  assert.equal(
    storageTs.includes('env("R2_PRIVATE_BUCKET_NAME")?.trim() || bucketName'),
    false,
  );
  assert.match(storageTs, /private_bucket_not_configured/);
  assert.match(storageTs, /invalid_bucket_name/);
  assert.match(storageTs, /resolveTargetBucketForPurpose/);
  assert.match(storageTs, /isAllowedR2Bucket/);
});

test("r2-media enforces private bucket config, allowlisted buckets, and admin-sign-read", () => {
  assert.match(r2MediaTs, /resolveTargetBucketForPurpose\(r2Config,\s*typedPurpose\)/);
  assert.match(r2MediaTs, /Private R2 media bucket is not configured/);
  assert.match(r2MediaTs, /isAllowedR2Bucket\(r2Config,\s*requestedBucket\)/);
  assert.match(r2MediaTs, /case\s*"admin-sign-read"|body\.action\s*===\s*"admin-sign-read"/);
  assert.match(r2MediaTs, /eq\("role",\s*"SUPER_ADMIN"\)/);
});
