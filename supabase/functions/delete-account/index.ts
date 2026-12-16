import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  AccountDeletionFailure,
  deleteAccountData,
} from "./account_deletion.ts";

const ALLOWED_ORIGIN = Deno.env.get("ALLOWED_ORIGIN") ?? "https://vyom.app";

const corsHeaders = {
  "Access-Control-Allow-Origin": ALLOWED_ORIGIN,
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

/** @param {number} status @param {Record<string, unknown>} body */
const jsonResponse = (status, body) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse(405, { error: "Method not allowed" });
  }

  const authorization = req.headers.get("Authorization");
  const token = authorization?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) {
    return jsonResponse(401, { error: "Authentication required" });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return jsonResponse(503, {
      success: false,
      retryable: true,
      error: "Account deletion is not configured",
    });
  }

  const requestId = crypto.randomUUID();
  let phase = "authentication";
  try {
    const userClient = createClient(supabaseUrl, anonKey, {
      auth: { autoRefreshToken: false, persistSession: false },
      global: { headers: { Authorization: `Bearer ${token}` } },
    });
    const { data, error: authError } = await userClient.auth.getUser(token);
    if (authError || !data.user) {
      return jsonResponse(401, { error: "Invalid or expired session" });
    }

    phase = "account_data_cleanup";
    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    await deleteAccountData(data.user.id, {
      async listConversationIds(userId) {
        const ids: string[] = [];
        const pageSize = 500;
        for (let offset = 0; ; offset += pageSize) {
          const { data: conversations, error } = await adminClient
            .from("conversations")
            .select("id")
            .or(`participant_a.eq.${userId},participant_b.eq.${userId}`)
            .range(offset, offset + pageSize - 1);
          if (error) throw new Error("conversation_lookup_failed");
          ids.push(
            ...(conversations ?? []).map((conversation) =>
              String(conversation.id)
            ),
          );
          if ((conversations ?? []).length < pageSize) break;
        }
        return ids;
      },
      async listStorageObjects(bucket, prefix, offset, limit) {
        const { data: entries, error } = await adminClient.storage
          .from(bucket)
          .list(prefix, { limit, offset });
        if (error) throw new Error("storage_list_failed");
        return (entries ?? []).map((entry) => ({
          name: entry.name,
          id: entry.id,
          metadata: entry.metadata,
        }));
      },
      async removeStorageObjects(bucket, paths) {
        const { error } = await adminClient.storage.from(bucket).remove(paths);
        if (error) throw new Error("storage_remove_failed");
      },
      async removeR2Media(userId) {
        const response = await fetch(
          `${supabaseUrl}/functions/v1/r2-media`,
          {
            method: "POST",
            headers: {
              apikey: serviceRoleKey,
              authorization: `Bearer ${serviceRoleKey}`,
              "content-type": "application/json",
            },
            body: JSON.stringify({ action: "delete-user", userId }),
          },
        );
        if (!response.ok) throw new Error("r2_media_cleanup_failed");
      },
      async deleteCallPushTokens(userId) {
        const { error } = await adminClient
          .from("call_push_tokens")
          .delete()
          .eq("user_id", userId);
        if (error) throw new Error("call_push_token_delete_failed");
      },
      async deleteAuthUser(userId) {
        const { error } = await adminClient.auth.admin.deleteUser(userId);
        if (error) throw new Error("auth_delete_failed");
      },
    });

    return jsonResponse(200, { success: true, requestId });
  } catch (error) {
    const failurePhase = error instanceof AccountDeletionFailure
      ? error.phase
      : phase;
    console.error(JSON.stringify({
      event: "account_deletion_failed",
      requestId,
      phase: failurePhase,
      errorType: error instanceof Error ? error.name : "unknown",
    }));
    return jsonResponse(503, {
      success: false,
      retryable: true,
      requestId,
      error: "Account deletion could not be completed. Retry the request.",
    });
  }
});
