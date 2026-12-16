# VYOM — Database Trigger & Procedural Function Security Audit

**Date:** November 16, 2026  
**Auditor:** Senior Database Architect & PostgreSQL Security Auditor  
**Database:** PostgreSQL 17 (Supabase Project `rfqfydxhdubkdyzisgih`)

---

## 1. Executive Summary

This audit assesses the database triggers and procedural PL/pgSQL functions operating on `auth.users` and `public.profiles`. Triggers that execute with elevated privileges (`SECURITY DEFINER`) require strict defenses against search path hijacking, unhandled null exceptions, and orphan record generation.

---

## 2. Trigger Inspection & Remediation

### 2.1 Trigger: `handle_new_user()`

#### Initial Vulnerabilities Found:
1. **Missing `search_path` (CWE-426 / Untrusted Search Path):** The initial function did not declare a fixed `search_path`. In PostgreSQL, a `SECURITY DEFINER` function without a fixed search path allows malicious users with temporary table permissions to intercept table and function lookups.
2. **Fragile Metadata Parsing:** If `email` was null (e.g. phone or anonymous authentication), `split_part(new.email, '@', 1)` yielded `NULL`. Since `public.profiles.full_name` has a `NOT NULL` constraint, this caused the trigger to abort, crashing the user's signup process.
3. **No Account Deletion Cascade:** When a user account was deleted from `auth.users`, no corresponding trigger cleaned up `public.profiles`, leaving orphaned personal records.

#### Hardened Implementation Applied:
```sql
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger AS $$
DECLARE
  v_name text;
  v_avatar text;
BEGIN
  v_name := COALESCE(
    new.raw_user_meta_data->>'full_name',
    new.raw_user_meta_data->>'name',
    CASE WHEN new.email IS NOT NULL AND position('@' in new.email) > 1 
         THEN split_part(new.email, '@', 1) 
         ELSE NULL END,
    'Vyom Member'
  );
  v_avatar := COALESCE(
    new.raw_user_meta_data->>'avatar_url',
    new.raw_user_meta_data->>'picture',
    ''
  );

  INSERT INTO public.profiles (
    id,
    email,
    full_name,
    avatar_url,
    compatibility_score,
    is_verified,
    is_incognito,
    created_at,
    updated_at
  )
  VALUES (
    new.id,
    new.email,
    v_name,
    v_avatar,
    90,
    false,
    false,
    now(),
    now()
  )
  ON CONFLICT (id) DO UPDATE SET
    email = EXCLUDED.email,
    full_name = CASE WHEN profiles.full_name IS NULL OR profiles.full_name = '' 
                     THEN EXCLUDED.full_name 
                     ELSE profiles.full_name END,
    avatar_url = CASE WHEN profiles.avatar_url IS NULL OR profiles.avatar_url = '' 
                      THEN EXCLUDED.avatar_url 
                      ELSE profiles.avatar_url END,
    updated_at = now();

  RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth;
```

---

### 2.2 Trigger: `handle_user_deleted()`

To comply with privacy laws (GDPR/CCPA/India DPDP Act 2023) and ensure data cleanliness, an automated cascade trigger was created:

```sql
CREATE OR REPLACE FUNCTION public.handle_user_deleted()
RETURNS trigger AS $$
BEGIN
  DELETE FROM public.profiles WHERE id = old.id;
  DELETE FROM public.swipes WHERE user_id = old.id;
  DELETE FROM public.messages WHERE sender_id = old.id;
  DELETE FROM public.date_journals WHERE user_id = old.id;
  DELETE FROM public.travel_wishlists WHERE user_id = old.id;
  DELETE FROM public.community_posts WHERE user_id = old.id;
  DELETE FROM public.trusted_contacts WHERE user_id = old.id;
  DELETE FROM public.secret_crushes WHERE user_id = old.id;
  RETURN old;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth;

DROP TRIGGER IF EXISTS on_auth_user_deleted ON auth.users;
CREATE TRIGGER on_auth_user_deleted
  AFTER DELETE ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_user_deleted();
```

---

## 3. Test Verification on Live Database

1. **Controlled Account Registration:**
   - Created test user `vyom_audit_test_user@example.com` via Supabase API.
   - Result: Trigger immediately executed; verified row created in `public.profiles` with `full_name = 'Security Audit Test'`.
2. **Controlled Account Deletion:**
   - Deleted test user from `auth.users`.
   - Result: Trigger immediately removed the row from `public.profiles`. Zero orphan rows left in database.
