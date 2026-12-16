# VYOM Blockers & External Dependencies

The following capabilities require external credentials, console configuration, or third-party SDKs and are explicitly surfaced as blocked rather than mocked:

1. **Live LLM AI Responses (`ai-wingman` Edge Function)**
   - **Blocker:** `GEMINI_API_KEY` must be configured in Supabase Dashboard -> Project Settings -> Edge Functions -> Secrets.
   - **Behavior:** `SupabaseEdgeAiProvider` returns `AiCapabilityStatus.blockedProvider` and `AiService` surfaces `[AI Provider Unavailable]` when the Edge Function is unconfigured.

2. **Voice & Video Peer-to-Peer Calling (Pure WebRTC)**
   - **Source status:** The repository includes `flutter_webrtc`, private Realtime call signaling, call authorization, and the `call-turn-credentials` Edge Function. This supersedes the earlier statement that no WebRTC implementation exists.
   - **Blocker:** The deployed Metered credential rotation schedule, Edge Function configuration, and real network connectivity have not been verified. No in-repository scheduled caller for TURN credential rotation was found.
   - **Behavior:** The client requests TURN credentials through the authenticated backend and falls back to STUN-only connectivity if TURN credentials are unavailable. Real device, NAT traversal, background/foreground, reconnect, and remote service behavior remain unverified.

3. **Google Play Billing / Subscriptions (`paywall_screen.dart`)**
   - **Blocker:** Google Play Console merchant account, published app track, and `in_app_purchase` / RevenueCat billing SKUs are not configured.
   - **Behavior:** Paywall displays an explicit configuration notice instead of faking a purchase.

4. **Biometric Selfie / Video Liveness Verification (`selfie_verification_screen.dart`, `video_verification_screen.dart`)**
   - **Blocker:** No on-device/cloud ML biometric face-matching SDK is connected.
   - **Behavior:** The repository supports camera-captured JPEG selfies and MP4 verification clips, with a forward Storage MIME allowlist. The bucket remains private and owner/admin scoped. No server-side upload-size cap is defined; choose one before staging. Automated biometric identity verification and deployed Storage behavior remain unverified.

5. **Account Deletion (`delete-account` Edge Function)**
   - **Blocker:** Deploy `supabase/functions/delete-account` and verify the database cascades deletion of all user-owned records.
   - **Behavior:** The app now reports deletion as successful only after the Edge Function confirms it; failures leave the user signed in and show an error.

6. **Nearby Discovery (Supabase migration)**
   - **Blocker:** Apply `supabase/migrations/202605120001_nearby_discovery.sql` before expecting location-filtered results.
   - **Behavior:** After authentication, the app explains the optional location use before requesting approximate access and stores coordinates rounded to about 1 km. Nearby people, community posts, and Vibe videos are queried within 50 km; denying permission keeps the standard feeds available.

7. **Least-Privilege Android Permissions**
   - **Behavior:** Approximate location is requested after authentication; camera and microphone are requested only when their capture/call features are opened. Image selection uses the system picker, so broad media/storage access is not declared. Push notifications are not requested because push delivery is not configured. Settings provides a shortcut to the device's app-permission controls.

8. **Follower Counts (Supabase migration)**
   - **Blocker:** Apply `supabase/migrations/202611280001_follow_stats.sql` so the app can read aggregate counts without requiring access to individual follow rows.
   - **Behavior:** Profile follower/following totals use the authenticated `get_follow_stats_v1` RPC; the function returns counts only, not follower identities.
