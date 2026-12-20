import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
  "Cache-Control": "no-store",
};

function json(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return json(405, { error: "POST required" });
  }

  const authorization = request.headers.get("Authorization");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (
    !authorization?.startsWith("Bearer ") ||
    !supabaseUrl ||
    !anonKey ||
    !serviceRoleKey
  ) {
    return json(401, { error: "A valid Vyom session is required" });
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: { user }, error: authError } = await userClient.auth.getUser();
  if (authError || !user) {
    return json(401, { error: "Session is invalid or expired" });
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const [
    profileResult,
    mediaResult,
    postResult,
    journalResult,
    crushResult,
    swipeResult,
    wishlistResult,
    contactResult,
    reportResult,
    onboardingResult,
    conversationResult,
  ] = await Promise.all([
    adminClient.from("profiles").select("*").eq("id", user.id).maybeSingle(),
    adminClient
      .from("user_media")
      .select("object_key, media_kind, content_type, byte_size, created_at")
      .eq("user_id", user.id)
      .order("created_at", { ascending: true }),
    adminClient.from("community_posts").select("*").eq("user_id", user.id),
    adminClient.from("date_journals").select("*").eq("user_id", user.id),
    adminClient.from("secret_crushes").select("*").eq("user_id", user.id),
    adminClient.from("swipes").select("*").eq("user_id", user.id),
    adminClient.from("travel_wishlists").select("*").eq("user_id", user.id),
    adminClient.from("trusted_contacts").select("*").eq("user_id", user.id),
    adminClient
      .from("user_reports")
      .select("*")
      .or(`reporter_id.eq.${user.id},reported_user_id.eq.${user.id}`),
    adminClient
      .from("onboarding_progress")
      .select("steps,completed,updated_at")
      .eq("user_id", user.id)
      .maybeSingle(),
    adminClient
      .from("conversations")
      .select("id")
      .or(`participant_a.eq.${user.id},participant_b.eq.${user.id}`),
  ]);

  const errors = [
    profileResult,
    mediaResult,
    postResult,
    journalResult,
    crushResult,
    swipeResult,
    wishlistResult,
    contactResult,
    reportResult,
    onboardingResult,
    conversationResult,
  ].some((result) => result.error);
  if (errors) {
    console.error("Account export query failed", { userId: user.id });
    return json(500, {
      error: "Account data could not be collected. Please try again later.",
    });
  }

  const conversationIds = (conversationResult.data ?? []).map((row) => row.id);
  const { data: messages, error: messagesError } = conversationIds.length
    ? await adminClient
        .from("messages")
        .select("*")
        .in("conversation_id", conversationIds)
        .order("created_at", { ascending: true })
    : { data: [], error: null };
  if (messagesError) {
    console.error("Account export messages query failed", { userId: user.id });
    return json(500, {
      error: "Account data could not be collected. Please try again later.",
    });
  }

  return json(200, {
    exported_at: new Date().toISOString(),
    coverage: [
      "auth_user",
      "profile",
      "community_posts",
      "date_journals",
      "secret_crushes",
      "swipes",
      "messages",
      "travel_wishlists",
      "trusted_contacts",
      "user_reports",
      "onboarding_progress",
      "user_media_metadata",
    ],
    auth_user: {
      id: user.id,
      email: user.email,
      created_at: user.created_at,
    },
    profile: profileResult.data,
    community_posts: postResult.data ?? [],
    date_journals: journalResult.data ?? [],
    secret_crushes: crushResult.data ?? [],
    swipes: swipeResult.data ?? [],
    messages: messages ?? [],
    travel_wishlists: wishlistResult.data ?? [],
    trusted_contacts: contactResult.data ?? [],
    user_reports: reportResult.data ?? [],
    onboarding_progress: onboardingResult.data,
    user_media_metadata: mediaResult.data ?? [],
  });
});
