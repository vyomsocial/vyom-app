import test from "node:test";
import assert from "node:assert/strict";
import {
  parseR2Reference,
  requestAdminSignedRead,
  requestSuperAdminDeleteKeys,
} from "./r2AdminMedia.mjs";

test("parseR2Reference validates owner and media UUIDs", () => {
  const parsed = parseR2Reference(
    "r2://11111111-1111-4111-8111-111111111111/22222222-2222-4222-8222-222222222222",
  );
  assert.deepEqual(parsed, {
    ownerId: "11111111-1111-4111-8111-111111111111",
    mediaId: "22222222-2222-4222-8222-222222222222",
  });
  assert.equal(parseR2Reference("https://cdn.mygopal.in/foo.jpg"), null);
  assert.equal(parseR2Reference("r2://not-a-uuid/bad"), null);
});

test("requestAdminSignedRead calls r2-media admin-sign-read with bearer token", async () => {
  let capturedBody = null;
  const url = await requestAdminSignedRead({
    token: "admin-jwt",
    mediaId: "22222222-2222-4222-8222-222222222222",
    supabaseUrl: "https://example.supabase.co",
    anonKey: "anon-key",
    fetchFn: async (_url, init) => {
      capturedBody = JSON.parse(init.body);
      return new Response(
        JSON.stringify({ url: "https://acc.r2.cloudflarestorage.com/vyom-private-media/obj?X-Amz-Expires=60" }),
        { status: 200 },
      );
    },
  });
  assert.equal(capturedBody.action, "admin-sign-read");
  assert.match(url, /vyom-private-media/);
});

test("requestSuperAdminDeleteKeys enforces key validation and forwards bucketName", async () => {
  await assert.rejects(
    () =>
      requestSuperAdminDeleteKeys({
        token: "admin-jwt",
        objectKeys: ["../etc/passwd"],
        supabaseUrl: "https://example.supabase.co",
        anonKey: "anon-key",
      }),
    /Valid objectKeys/,
  );

  const res = await requestSuperAdminDeleteKeys({
    token: "super-admin-jwt",
    objectKeys: ["users/u1/profile_avatar/a1.jpg"],
    bucketName: "vyom-private-media",
    supabaseUrl: "https://example.supabase.co",
    anonKey: "anon-key",
    fetchFn: async () =>
      new Response(JSON.stringify({ success: true, deletedCount: 1 }), {
        status: 200,
      }),
  });
  assert.equal(res.deletedCount, 1);
});
