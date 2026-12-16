# VYOM — Batch C Social Features Report

Date: 2026-12-07  
Scope: Stories creation/24h expiry/deletion, Community realtime group chat, Chat camera/gallery/video attachments

## Summary of Changes

| Feature | Status | Implementation |
| --- | --- | --- |
| Stories (`24h` expiry & deletion) | Implemented in Flutter & SQL (`SQL NOT DEPLOYED`) | Added `public.stories` table with 24-hour `expires_at` default and block-filtered/owner-scoped RLS in [202612071003_batch_c_social_features.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612071003_batch_c_social_features.sql). Updated [profile_stories_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/connections/screens/profile_stories_screen.dart) to load active `stories`, create new camera/gallery stories with optional captions, and delete own stories. |
| Community Realtime Group Chat | Implemented in Flutter & SQL (`SQL NOT DEPLOYED`) | Added `public.community_messages` table, membership-scoped RLS, and `supabase_realtime` publication registration in [202612071003_batch_c_social_features.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612071003_batch_c_social_features.sql). Created [community_chat_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/community/screens/community_chat_screen.dart) and wired it into joined community tiles in [community_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/community/screens/community_screen.dart). |
| Chat Attachments (Camera / Photo / Video) | Implemented in Flutter & SQL (`SQL NOT DEPLOYED`) | Created private `chat-media` bucket (25 MiB limit, strict MIME allowlist, conversation-scoped RLS) in [202612071003_batch_c_social_features.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612071003_batch_c_social_features.sql), registered `'chat-media'` in [storage_media_service.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/services/storage_media_service.dart), added camera/gallery/video attachment picker & `_ChatVideoPreviewDialog` in [individual_chat_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/chat/screens/individual_chat_screen.dart), and added `stories/` + `chat-media` cleanup to [account_deletion.ts](file:///c:/Users/Administrator/Desktop/Vyom/supabase/functions/delete-account/account_deletion.ts). |

## Verification

- `flutter test --no-pub test/batch_c_social_features_test.dart`: **2/2 passed**.
- SQL migration `202612071003_batch_c_social_features.sql`: **RUNTIME NOT VERIFIED** (not deployed to remote).
