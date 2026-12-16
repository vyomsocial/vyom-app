import assert from "node:assert/strict";
import test from "node:test";

import { deleteAccountData } from "./account_deletion.ts";

const userId = "00000000-0000-0000-0000-000000000101";
const conversationId = "00000000-0000-0000-0000-000000000301";

class FakeStore {
  operations = [];
  prefixes = [];
  removed = [];
  failRemoveBucket = null;
  failR2Cleanup = false;
  failPushTokenDelete = false;

  async listConversationIds(id) {
    this.operations.push(`conversations:${id}`);
    return [conversationId];
  }

  async listStorageObjects(bucket, prefix) {
    this.prefixes.push(`${bucket}/${prefix}`);
    if (bucket === "avatars" && prefix === userId) {
      return [
        { name: "avatar.jpg", id: "avatar-object", metadata: {} },
        { name: "gallery", id: null, metadata: null },
      ];
    }
    if (bucket === "avatars" && prefix === `${userId}/gallery`) {
      return [{ name: "one.jpg", id: "gallery-object", metadata: {} }];
    }
    if (bucket === "photos" && prefix === userId) {
      return [{ name: "post.jpg", id: "post-object", metadata: {} }];
    }
    if (bucket === "photos" && prefix === `reels/${userId}`) {
      return [{ name: "reel.mp4", id: "reel-object", metadata: {} }];
    }
    if (bucket === "private-profile-media" && prefix === userId) {
      return [{ name: "cover.jpg", id: "cover-object", metadata: {} }];
    }
    if (bucket === "verification-docs" && prefix === userId) {
      return [{ name: "selfie.jpg", id: "verification-object", metadata: {} }];
    }
    if (
      bucket === "profile-photos" &&
      prefix === `chat/${conversationId}/${userId}`
    ) {
      return [{ name: "attachment.jpg", id: "chat-object", metadata: {} }];
    }
    if (bucket === "profile-photos" && prefix === "chat") {
      return [
        { name: `chat_${userId}_partner`, id: null, metadata: null },
        { name: "chat_another-user_partner", id: null, metadata: null },
      ];
    }
    if (
      bucket === "profile-photos" &&
      prefix === `chat/chat_${userId}_partner`
    ) {
      return [{ name: "legacy.jpg", id: "legacy-chat-obj", metadata: {} }];
    }
    if (
      bucket === "profile-photos" &&
      prefix === "chat/chat_another-user_partner"
    ) {
      return [{ name: "other.jpg", id: "other-chat-obj", metadata: {} }];
    }
    return [];
  }

  async removeStorageObjects(bucket, paths) {
    this.operations.push(`remove:${bucket}`);
    if (this.failRemoveBucket === bucket) {
      throw new Error("simulated storage failure");
    }
    this.removed.push(...paths.map((path) => `${bucket}/${path}`));
  }

  async deleteCallPushTokens(id) {
    this.operations.push(`tokens:${id}`);
    if (this.failPushTokenDelete) {
      throw new Error("simulated token failure");
    }
  }

  async deleteAuthUser(id) {
    this.operations.push(`auth:${id}`);
  }

  async removeR2Media(id) {
    this.operations.push(`r2:${id}`);
    if (this.failR2Cleanup) {
      throw new Error("simulated R2 failure");
    }
  }
}

test("deletes only scoped media before tokens and the Auth account", async () => {
  const store = new FakeStore();

  await deleteAccountData(userId, store);

  assert.ok(
    store.removed.includes(
      `profile-photos/chat/${conversationId}/${userId}/attachment.jpg`,
    ),
  );
  assert.ok(
    store.removed.includes(
      `profile-photos/chat/chat_${userId}_partner/legacy.jpg`,
    ),
  );
  assert.ok(!store.removed.some((path) => path.includes("other.jpg")));
  assert.ok(store.removed.includes(`photos/reels/${userId}/reel.mp4`));
  assert.ok(!store.removed.some((path) => path.includes("another-user")));
  assert.deepEqual(store.operations.slice(-3), [
    `r2:${userId}`,
    `tokens:${userId}`,
    `auth:${userId}`,
  ]);
});

test("keeps Auth and push tokens when Storage cleanup fails", async () => {
  const store = new FakeStore();
  store.failRemoveBucket = "photos";

  await assert.rejects(() => deleteAccountData(userId, store));
  assert.ok(!store.operations.some((operation) => operation.startsWith("auth:")));
  assert.ok(
    !store.operations.some((operation) => operation.startsWith("tokens:")),
  );
});

test("keeps the Auth account when notification-token cleanup fails", async () => {
  const store = new FakeStore();
  store.failPushTokenDelete = true;

  await assert.rejects(() => deleteAccountData(userId, store));
  assert.ok(!store.operations.some((operation) => operation.startsWith("auth:")));
});

test("keeps the Auth account and tokens when R2 cleanup fails", async () => {
  const store = new FakeStore();
  store.failR2Cleanup = true;

  await assert.rejects(() => deleteAccountData(userId, store));
  assert.ok(!store.operations.some((operation) => operation.startsWith("auth:")));
  assert.ok(!store.operations.some((operation) => operation.startsWith("tokens:")));
});
