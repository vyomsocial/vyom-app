# VYOM Owner Setup Instructions (External Secrets & Consoles)

**Never paste secret values into chat or commit them to Git.** Configure all values directly in the Supabase Dashboard / CLI, GitHub Repository Settings, and Google Play Console.

---

## 1. TURN Credential Rotation (Calling)

1. Generate a high-entropy random secret (`TURN_ROTATOR_SECRET`).
2. **Supabase Dashboard → Project Settings → Edge Functions → Secrets** (or `supabase secrets set`):
   - `TURN_ROTATOR_SECRET` = `<generated secret>`
3. **GitHub Repository → Settings → Secrets and variables → Actions**:
   - `SUPABASE_URL` = `https://rfqfydxhdubkdyzisgih.supabase.co`
   - `SUPABASE_ANON_KEY` = `<your project anon key>`
   - `TURN_ROTATOR_SECRET` = `<same generated secret>`
4. **GitHub Actions → `Rotate Metered TURN Credentials` → Run workflow** once to populate `public.turn_credential_cache`.

---

## 2. Guardian Consent Email Delivery

1. In **Resend**, verify your sender domain and create an API key.
2. **Supabase Edge Function Secrets**:
   - `RESEND_API_KEY` = `<Resend API key>`
   - `GUARDIAN_CONSENT_FROM_EMAIL` = `<verified sender email, e.g. guardian@vyomsocial.com>`
   - `GUARDIAN_CONSENT_APP_URL` = `https://admin.vyomsocial.com/guardian-consent/verify`
3. Test with a dedicated test teen account and an owner-approved test guardian email.

---

## 3. AI Wingman Provider Key

Live `admin_ai_provider_config` currently uses `provider = 'gemini'`, `model = 'gemini-2.0-flash'`, `api_key = ''` (falling back to `GEMINI_API_KEY`). Live smoke testing returned `502 AI provider request failed`.

- Either update `GEMINI_API_KEY` in **Supabase Edge Function Secrets** with a valid Google AI Studio key, **or** set an active provider/model/key in **Admin Panel (`https://admin.vyomsocial.com/`)**.
- Approve re-deploying `supabase/functions/ai-wingman` if you want the new non-secret upstream HTTP status logging (`ai_provider_http_error`) live.

---

## 4. Google Play Billing & RTDN

1. **Google Play Console (`com.connect.vyom`):**
   - Create and activate:
     - `vyom_premium` (Subscription with active base plan)
     - `vyom_profile_boost` (One-time consumable product)
     - `vyom_call_credits` (One-time consumable product)
   - Invite your Google Cloud service account and grant **View financial data** + **Manage orders and subscriptions**.
   - Enable **Google Play Android Developer API** in Google Cloud.
2. **Supabase Edge Function Secrets:**
   - `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` = `<service account JSON>`
   - `ANDROID_PACKAGE_NAME` = `com.connect.vyom`
   - `GOOGLE_PLAY_RTDN_SECRET` = `<high-entropy shared secret>`
3. **Database & Functions (after approval):**
   - Apply `supabase/migrations/20261220120000_google_play_billing.sql`.
   - Deploy `verify-play-purchase` (`verify_jwt: true`) and `google-play-rtdn` (`verify_jwt: false`).
   - Configure Play Console Pub/Sub push endpoint to `https://rfqfydxhdubkdyzisgih.supabase.co/functions/v1/google-play-rtdn?key=<GOOGLE_PLAY_RTDN_SECRET>`.
