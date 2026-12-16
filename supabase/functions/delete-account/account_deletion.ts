export interface StorageEntry {
  name: string;
  id: string | null;
  metadata: unknown | null;
}

export interface AccountDeletionStore {
  listConversationIds(userId: string): Promise<string[]>;
  listStorageObjects(
    bucket: string,
    prefix: string,
    offset: number,
    limit: number,
  ): Promise<StorageEntry[]>;
  removeStorageObjects(bucket: string, paths: string[]): Promise<void>;
  removeR2Media(userId: string): Promise<void>;
  deleteCallPushTokens(userId: string): Promise<void>;
  deleteAuthUser(userId: string): Promise<void>;
}

export class AccountDeletionFailure extends Error {
  readonly phase: string;

  constructor(phase: string) {
    super(`Account deletion failed during ${phase}.`);
    this.name = "AccountDeletionFailure";
    this.phase = phase;
  }
}

const pageSize = 100;
const removalBatchSize = 100;

function isSafePathSegment(value: string): boolean {
  return value.length > 0 &&
    value !== "." &&
    value !== ".." &&
    !/[\\/\u0000-\u001f]/.test(value);
}

async function listOwnedFiles(
  store: AccountDeletionStore,
  bucket: string,
  prefix: string,
): Promise<string[]> {
  const pendingFolders = [prefix];
  const visitedFolders = new Set<string>();
  const files = new Set<string>();

  while (pendingFolders.length > 0) {
    const folder = pendingFolders.pop()!;
    if (!visitedFolders.add(folder)) continue;

    let offset = 0;
    while (true) {
      let entries: StorageEntry[];
      try {
        entries = await store.listStorageObjects(
          bucket,
          folder,
          offset,
          pageSize,
        );
      } catch {
        throw new AccountDeletionFailure(`storage_list_${bucket}`);
      }

      for (const entry of entries) {
        if (!isSafePathSegment(entry.name)) {
          throw new AccountDeletionFailure(`storage_path_${bucket}`);
        }
        const path = `${folder}/${entry.name}`;
        if (entry.id === null && entry.metadata === null) {
          pendingFolders.push(path);
        } else {
          files.add(path);
        }
      }

      if (entries.length < pageSize) break;
      offset += entries.length;
    }
  }

  return [...files];
}

async function removeOwnedPrefix(
  store: AccountDeletionStore,
  bucket: string,
  prefix: string,
): Promise<void> {
  const files = await listOwnedFiles(store, bucket, prefix);
  for (let offset = 0; offset < files.length; offset += removalBatchSize) {
    try {
      await store.removeStorageObjects(
        bucket,
        files.slice(offset, offset + removalBatchSize),
      );
    } catch {
      throw new AccountDeletionFailure(`storage_remove_${bucket}`);
    }
  }
}

export async function deleteAccountData(
  userId: string,
  store: AccountDeletionStore,
): Promise<void> {
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
    .test(userId)) {
    throw new AccountDeletionFailure("user_id_validation");
  }

  let conversationIds: string[];
  try {
    conversationIds = await store.listConversationIds(userId);
  } catch {
    throw new AccountDeletionFailure("conversation_lookup");
  }
  if (conversationIds.some((id) => !isSafePathSegment(id))) {
    throw new AccountDeletionFailure("conversation_path_validation");
  }

  const ownedPrefixes = [
    { bucket: "avatars", prefix: userId },
    { bucket: "photos", prefix: userId },
    { bucket: "photos", prefix: `reels/${userId}` },
    { bucket: "photos", prefix: `stories/${userId}` },
    { bucket: "private-profile-media", prefix: userId },
    { bucket: "verification-docs", prefix: userId },
    ...conversationIds.map((conversationId) => ({
      bucket: "profile-photos",
      prefix: `chat/${conversationId}/${userId}`,
    })),
    ...conversationIds.map((conversationId) => ({
      bucket: "chat-media",
      prefix: `chat/${conversationId}/${userId}`,
    })),
  ];

  for (const { bucket, prefix } of ownedPrefixes) {
    await removeOwnedPrefix(store, bucket, prefix);
  }

  // Legacy profile-photos/chat/chat_<userId>_<partnerId> folders
  const legacyPrefix = `chat_${userId}_`;
  const chatEntries = await store.listStorageObjects("profile-photos", "chat");
  for (const entry of chatEntries) {
    if (
      entry.id === null &&
      isSafePathSegment(entry.name) &&
      entry.name.startsWith(legacyPrefix)
    ) {
      await removeOwnedPrefix(store, "profile-photos", `chat/${entry.name}`);
    }
  }

  try {
    await store.removeR2Media(userId);
  } catch {
    throw new AccountDeletionFailure("r2_media_cleanup");
  }

  try {
    await store.deleteCallPushTokens(userId);
  } catch {
    throw new AccountDeletionFailure("call_push_tokens");
  }

  try {
    await store.deleteAuthUser(userId);
  } catch {
    throw new AccountDeletionFailure("auth_delete");
  }
}
