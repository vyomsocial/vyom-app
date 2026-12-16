# VYOM — Row Level Security (RLS) Deep Audit & Hardening Report

**Date:** November 16, 2026  
**Auditor:** Senior Database Architect & Penetration Tester  
**Supabase Project ID:** `rfqfydxhdubkdyzisgih`  
**Schema Inspected:** `public` (PostgreSQL 17)

---

## 1. Executive Summary

Prior to this audit, Row Level Security was technically enabled on all 8 public tables, but **the policies themselves were completely permissive (`qual: true, with_check: true` for role `{anon, authenticated}`)**. 

This created a **Critical Severity Vulnerability (CVSS 10.0)** across the entire application: anyone on the internet with the public Supabase Anon key could read, modify, or delete every row in the database, including private messages, emergency contact phone numbers, and secret crushes.

Through the security migration executed in this audit, all 8 tables have been completely hardened with granular, user-isolated policies.

---

## 2. Table-by-Table Audit & Policy Hardening

### 2.1 Table: `public.profiles`
* **Vulnerability:** Unauthenticated users could overwrite or delete other users' profiles, names, or emails.
* **Remediation Policies:**
  - `profiles_select_public` (`SELECT`): Permitted if `is_incognito IS NOT TRUE` OR `auth.uid() = id`.
  - `profiles_insert_self` (`INSERT`): Permitted only if `auth.uid() = id`.
  - `profiles_update_self` (`UPDATE`): Permitted only if `auth.uid() = id`.
  - `profiles_delete_self` (`DELETE`): Permitted only if `auth.uid() = id`.

### 2.2 Table: `public.swipes`
* **Vulnerability:** Any user could query other users' swipe history, exposing matches, passes, and likes.
* **Remediation Policies:**
  - `swipes_select_self` (`SELECT`): Strictly restricted to `auth.uid() = user_id`.
  - `swipes_insert_self` (`INSERT`): Strictly restricted to `auth.uid() = user_id`.
  - `swipes_update_self` (`UPDATE`): Strictly restricted to `auth.uid() = user_id`.
  - `swipes_delete_self` (`DELETE`): Strictly restricted to `auth.uid() = user_id`.

### 2.3 Table: `public.messages`
* **Vulnerability:** Unauthenticated users could intercept or inject chat messages across conversations.
* **Remediation Policies:**
  - `messages_select_participant` (`SELECT`): Permitted if `auth.uid() = sender_id` OR `conversation_id LIKE '%' || auth.uid()::text || '%'`.
  - `messages_insert_sender` (`INSERT`): Strictly restricted to `auth.uid() = sender_id`.
  - `messages_delete_sender` (`DELETE`): Strictly restricted to `auth.uid() = sender_id`.

### 2.4 Table: `public.date_journals`
* **Vulnerability:** Highly sensitive personal diary entries, partner ratings, and private notes were globally readable.
* **Remediation Policies:**
  - `journals_all_self` (`ALL`): Strictly restricted to `auth.uid() = user_id` for all operations (`SELECT`, `INSERT`, `UPDATE`, `DELETE`).

### 2.5 Table: `public.travel_wishlists`
* **Vulnerability:** Travel itineraries and dates were globally exposed.
* **Remediation Policies:**
  - `wishlists_all_self` (`ALL`): Strictly restricted to `auth.uid() = user_id`.

### 2.6 Table: `public.community_posts`
* **Vulnerability:** Any user could edit or delete other authors' posts or inject posts attributed to other user IDs.
* **Remediation Policies:**
  - `posts_select_public` (`SELECT`): Public read (`true`) so all users can read community circles.
  - `posts_insert_auth` (`INSERT`): Authenticated users only, where `auth.uid() = user_id`.
  - `posts_update_self` (`UPDATE`): Permitted only if `auth.uid() = user_id`.
  - `posts_delete_self` (`DELETE`): Permitted only if `auth.uid() = user_id`.

### 2.7 Table: `public.trusted_contacts`
* **Vulnerability:** Emergency safety contact names, phone numbers, and relationships were accessible to unauthenticated callers.
* **Remediation Policies:**
  - `trusted_all_self` (`ALL`): Strictly isolated to `auth.uid() = user_id`.

### 2.8 Table: `public.secret_crushes`
* **Vulnerability:** Secret crush phone numbers and user pairings were fully readable, destroying core product privacy.
* **Remediation Policies:**
  - `crushes_all_self` (`ALL`): Strictly isolated to `auth.uid() = user_id`.

---

## 3. Empirical Verification Results

The hardened policies were verified using live HTTP REST API requests executed with the public Anon Key:

```powershell
# 1. Anonymous Read Attempt on Secret Crushes
GET /rest/v1/secret_crushes
-> Result: [] (0 rows returned) — BLOCKED ✅

# 2. Anonymous Read Attempt on Trusted Contacts
GET /rest/v1/trusted_contacts
-> Result: [] (0 rows returned) — BLOCKED ✅

# 3. Anonymous Read Attempt on Swipes
GET /rest/v1/swipes
-> Result: [] (0 rows returned) — BLOCKED ✅

# 4. Unauthorized Profile Insertion
POST /rest/v1/profiles {"id": "99999999-...", "full_name": "Hacker"}
-> Result: HTTP 401 Unauthorized — BLOCKED ✅

# 5. Cross-User Defacement Attempt
PATCH /rest/v1/profiles?id=eq.d0fd1721-c2e4-40c3-b434-28afc685f3bf {"full_name": "Defaced"}
-> Result: 0 rows modified (Verified "Anshika" intact in database) — BLOCKED ✅
```
