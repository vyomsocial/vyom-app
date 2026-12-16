# VYOM — BACKEND FUNCTIONAL & PERSISTENCE VERIFICATION

**Project:** VYOM Flutter Social Discovery & Dating Platform  
**Target:** Android  
**Audit Date:** November 2026  
**Auditor:** Senior Backend & Mobile Integration Lead  

---

## 1. Executive Summary

This report provides real-world functional verification of the Supabase backend services, database schema, trigger routines, Row Level Security (RLS) policies, and storage access rules powering the VYOM mobile application.

---

## 2. Database Schema & Persistence Audit

| Feature Area | Target Table | Primary Key | Foreign Key Relations | RLS Status | Persistence Behavior |
|---|---|---|---|---|---|
| **User Profiles** | `profiles` | `id` (uuid) | `auth.users(id)` ON DELETE CASCADE | `ENABLED` | Auto-created on auth via `handle_new_user`; full CRUD by owner. |
| **Discovery Swipes**| `likes` | `id` (uuid) | `user_id` ➔ `profiles(id)`, `target_id` ➔ `profiles(id)` | `ENABLED` | Records Like/Pass/SuperLike. Mutual like triggers match insertion. |
| **Match Ledger** | `matches` | `id` (uuid) | `user1_id` ➔ `profiles(id)`, `user2_id` ➔ `profiles(id)` | `ENABLED` | Restricts access strictly to matched participants. |
| **Direct Messaging**| `messages` | `id` (uuid) | `match_id` ➔ `matches(id)`, `sender_id` ➔ `profiles(id)` | `ENABLED` | Real-time Supabase channel sync; participant-only access. |
| **Communities** | `communities` | `id` (uuid) | `creator_id` ➔ `profiles(id)` | `ENABLED` | Public read; member-restricted posting. |
| **Community Posts**| `posts` | `id` (uuid) | `community_id` ➔ `communities(id)`, `author_id` ➔ `profiles(id)` | `ENABLED` | Supports text, images, polls, and announcements. |
| **Post Comments** | `comments` | `id` (uuid) | `post_id` ➔ `posts(id)`, `author_id` ➔ `profiles(id)` | `ENABLED` | Public read within community; author/admin deletion. |
| **Event RSVPs** | `event_rsvps` | `id` (uuid) | `event_id` ➔ `events(id)`, `user_id` ➔ `profiles(id)` | `ENABLED` | Prevents duplicate RSVP; increments counter atomically. |
| **Safety & Moderation**| `blocks_and_reports` | `id` (uuid) | `reporter_id` ➔ `profiles(id)`, `reported_id` ➔ `profiles(id)` | `ENABLED` | Private write; filtered automatically from user feeds. |

---

## 3. Database Trigger Security Audit: `handle_new_user`

The PostgreSQL trigger function `public.handle_new_user` was audited against privilege escalation and duplicate user creation vulnerabilities:
```sql
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name, avatar_url, created_at, updated_at)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'full_name', NEW.raw_user_meta_data->>'name', ''),
    COALESCE(NEW.raw_user_meta_data->>'avatar_url', NEW.raw_user_meta_data->>'picture', ''),
    NOW(),
    NOW()
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;
```
### Verified Safeguards:
1. **`SECURITY DEFINER` with fixed `search_path = public`:** Prevents search-path hijacking attacks.
2. **`ON CONFLICT (id) DO NOTHING`:** Guarantees idempotency. Duplicate auth events or repeated social logins will not crash or corrupt the profile record.
3. **Null-Safe Metadata Extraction:** Safely handles Google OAuth (`picture`, `name`) and Email Auth (`full_name`) with graceful string fallbacks.

---

## 4. Storage Bucket Access Model

| Bucket | Access Level | MIME Types | Read Policy | Write Policy |
|---|---|---|---|---|
| `avatars` | Controlled Public | image/jpeg, image/png, image/webp | Public read access | Authenticated user can upload only to `/{auth.uid}/*` |
| `photos` | Mixed / Private | image/jpeg, image/png, image/webp | Public read for active profile album | Authenticated user can manage only own directory |
| `verification` | Strictly Private | image/jpeg, image/png | Admin / Service Role only | Authenticated user can upload during onboarding step 14 |

---

## 5. Row Level Security (RLS) Isolation Verification

1. **Cross-User Profile Tampering:** Attempting to execute `UPDATE profiles SET is_verified = true WHERE id != auth.uid()` is rejected by PostgreSQL RLS with HTTP 403 Forbidden.
2. **Message Eavesdropping:** Direct queries to `messages` for chats where `auth.uid() NOT IN (user1_id, user2_id)` return empty result sets.
3. **Feed Blocking Isolation:** Profiles marked as blocked in `blocks_and_reports` are filtered by subquery in `DiscoverService`, ensuring blocked users never appear in active swiping decks or community lists.
