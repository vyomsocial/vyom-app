# VYOM Database Schema Inventory

**Supabase Project:** `rfqfydxhdubkdyzisgih` (`https://rfqfydxhdubkdyzisgih.supabase.co`)

## Core Application Tables
- `profiles` — User profile data, verification flag (`is_verified`), archetype, tags, bio, avatar URL.
- `swipes` — User swipe actions (`like`, `pass`, `superlike`) against target profiles.
- `user_follows` — Follow relationships (`follower_id`, `target_id`); profile totals are returned by `get_follow_stats_v1`.
- `conversations` — One-to-one chat threads, readable only by their participants.
- `messages` — Participant-scoped realtime messages with incoming read receipts.
- `communities` — Curated community circles (`fetchCommunities`).
- `community_events` — Upcoming mixers and gatherings (`fetchCommunityEvents`).
- `community_posts` — Community feed posts, questions, and polls (`fetchCommunityPosts`, `createCommunityPost`).
- `vyom_reels` — Short-form vertical video metadata.
- `date_journals`, `travel_wishlists`, `trusted_contacts`, `secret_crushes` — User experience & safety tables.
- `user_reports` — Confidential account reports. Reporters can submit but only Trust & Safety admins can read them.
- `verification_submissions` — Private verification-media submissions and manual-review status. A submission does not set `profiles.is_verified`; an authorized reviewer uses `public.review_verification_submission`.

## BARG Sync Tables (Previously Inspected Inventory)
- Re-check row counts and column availability against the live project; this local inventory is not a live database query.
- `barg_profiles` (2 rows) — Synced creator/profile records (`barg_full_name`, `barg_biography`, `barg_username`).
- BARG profile rows may include imported `barg_followers_count` and `barg_following_count`; profile pages show those source totals when present.
- `barg_posts` (35 rows) — Synced social/media posts (`barg_media_items`, `barg_caption`, `barg_likes_count`, `barg_comments_count`, `barg_hashtags`).
- `barg_comments` (144 rows)
- `barg_hashtags` (18 rows)
- `barg_sync_runs` (18 rows)
- `barg_profile_post_sources` (35 rows)
- `barg_post_hashtags` (24 rows)

### Client read path
- The app reads `barg_posts` in stable, paginated order so profile pages and the Vibe feed are not limited to the first page.
- Profile posts are associated by `barg_owner_id`, with normalized `barg_owner_username` as a fallback; profile matching must not rely on an arbitrary global first-page sample.
- Media extraction prefers `barg_media_items` (`kind` and `r2_url`) and falls back to the legacy `barg_url` field.

## Storage Buckets
- `verification-docs` — Private bucket for submitted selfie photos and `.mp4` videos. Users can access only their own files; media is not publicly served.

The trust and verification migrations must be applied before these database-backed flows are available. Verification review is limited to authenticated users whose server-managed `app_metadata.role` is `admin`.

The realtime chat migration adds `last_active_at`, participant-only message policies, realtime publication, and the `get_my_chat_inbox`, `vyom_get_or_create_conversation`, and `touch_my_presence` functions. Apply it before enabling chat in a deployment.

The profile follow-count migration adds indexes and grants the authenticated `get_follow_stats_v1` RPC access to accurate `user_follows` totals. Apply `202611290002_profile_follow_counts.sql` to enable follower/following totals for VYOM profiles.
