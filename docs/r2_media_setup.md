# R2 media setup

The app sends media bytes directly to a private Cloudflare R2 bucket. Supabase
Edge Functions authenticate users, create short-lived S3-compatible upload and
download URLs, and store only media metadata in Postgres. Do not configure this
bucket as public or enable its `r2.dev` URL.

## Provision and deploy

1. Use the approved private R2 bucket `vyom`.
2. Create an R2 API token scoped to that bucket with object read/write access.
   Keep its access key and secret out of the Flutter app and source control.
3. Configure the Supabase Function secrets:

   ```powershell
   supabase secrets set `
     R2_ACCOUNT_ID=<cloudflare-account-id> `
     R2_ACCESS_KEY_ID=<bucket-scoped-access-key> `
     R2_SECRET_ACCESS_KEY=<bucket-scoped-secret> `
     R2_BUCKET_NAME=vyom `
     R2_MEDIA_ALLOWED_ORIGINS=<approved-web-origin> `
     --project-ref <approved-project-ref>
   ```

4. Apply the `media_assets` migration to staging, then production:

   ```powershell
   supabase db push --project-ref <approved-project-ref>
   ```

5. Deploy both functions. The `delete-account` function now removes the
   account's R2 objects before deleting the Auth user:

   ```powershell
   supabase functions deploy r2-media --project-ref <approved-project-ref>
   supabase functions deploy delete-account --project-ref <approved-project-ref>
   ```

6. If Flutter Web is enabled, set bucket CORS to the exact web origin with
   `PUT`, `GET`, and `HEAD`; allow `Content-Type` and `Range`. Native mobile
   requests do not rely on browser CORS.

The Edge Function import of `aws4fetch` is pinned in the source. Deploy from a
network that can resolve that Deno module. The app deliberately has no
Supabase-Storage fallback: missing R2 secrets or function deployment makes
uploads fail with an explicit error.

## Before releasing the app

Existing Supabase Storage files and references must be copied and reconciled
before deploying the client change. References can occur in profile URLs,
`profile_media`, `user_media`, community posts, reels, stories, chat message
content, and verification submissions. Copy each object to R2, verify its
content type, size, and checksum, then update its database reference to
`r2://<owner-uuid>/<asset-uuid>`. Keep the old objects until all references and
read paths have been validated; do not make a Supabase bucket public as a
shortcut.

The supplied production CDN is `https://cdn.mygopal.in`, but the current media
service does not use it: private reads use short-lived signed R2 URLs. Do not
assume CDN delivery is enabled until the serving path and access controls are
verified.

The repository does not contain Cloudflare credentials or an R2 inventory, so
the migration and deployment must be performed and verified against the
approved staging/production accounts before release. Do not copy production
objects or change production configuration as part of this source audit.
