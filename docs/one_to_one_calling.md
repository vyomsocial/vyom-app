# One-to-one calls

VYOM uses Flutter WebRTC for live audio/video and private Supabase Realtime
Broadcast channels for SDP/ICE signaling. Call metadata and state are stored in
`public.calls`; media and SDP/ICE payloads are not stored in Postgres.

The Android project already contains the Google Services Gradle plugin and an
Android Firebase configuration file. Its contents are intentionally not copied
into source or documentation. Verify in Firebase Console that the configured
Android app belongs to the intended project and that Firebase Cloud Messaging
is enabled.

## Database setup

After confirming the linked Supabase project, inspect and apply the migrations:

```powershell
supabase db push
```

The call migrations add participant-only call history access, guarded call
state RPCs, private Realtime authorization, a server-enforced three-hour call
limit, one-minute duration enforcement through `pg_cron`, private device-token
storage, and service-role-only notification/rotation controls. Migrations have
not been applied to a live Supabase project as part of this implementation.

Check scheduled duration enforcement after applying the migration:

```sql
select jobname, status, return_message, start_time, end_time
from cron.job_run_details
where jobid = (
  select jobid from cron.job where jobname = 'vyom-enforce-call-duration'
)
order by start_time desc
limit 20;
```

The database RPC also rejects an accepted call after its three-hour deadline,
so a missed scheduler run cannot extend the call when a participant returns or
tries to transition its state.

## Metered TURN

The implementation follows Metered's
[expiring credential guide](https://www.metered.ca/docs/turnserver-guides/expiring-turn-credentials/)
and [rotation guide](https://www.metered.ca/docs/turnserver-guides/rotating-turn-credentials/).
Metered recommends 48-hour credentials rotated every 24 hours; new credentials
may take up to two minutes to propagate. The Edge Function requests the
documented `expiryInSeconds` and `label`, validates the returned `apiKey` and
`expiryInSeconds`, then uses the credential-specific API key only for the
documented ICE-server GET. It stores/returns only the ICE server array and
never logs or persists either Metered API key. Cache expiry is calculated from
Metered's returned lifetime, and the cache read rejects credentials with less
than three hours and fifteen minutes remaining.

Check that the Metered plan permits the expiring-credential endpoints. Set the
secrets in Supabase; never put the account secret or rotator secret in Flutter,
Git, a URL, or a chat message:

```powershell
supabase secrets set METERED_APP_DOMAIN="<your Metered app domain>" METERED_SECRET_KEY="<Metered account Secret Key>" TURN_ROTATOR_SECRET="<long random secret generated locally>"
supabase functions deploy call-turn-credentials --no-verify-jwt
```

This Edge Function verifies the caller's Supabase JWT itself with Auth. The
separate rotation path requires `TURN_ROTATOR_SECRET`; normal Flutter clients
do not receive it. The database lease serializes rotations, while the
service-role-only control row records attempts, last success/failure, and
non-sensitive error codes. A second rotation is rejected while a lease is
active.

Store the function URL and the same random rotator secret in Supabase Vault:

```sql
select vault.create_secret(
  'https://<project-ref>.supabase.co/functions/v1/call-turn-credentials',
  'vyom_turn_function_url'
);
select vault.create_secret(
  '<same random rotator secret>',
  'vyom_turn_rotator_secret'
);
```

Schedule daily rotation, as recommended by Metered:

```sql
select cron.schedule(
  'vyom-metered-turn-credential-rotation',
  '17 0 * * *',
  $$
  select net.http_post(
    url := (
      select decrypted_secret
      from vault.decrypted_secrets
      where name = 'vyom_turn_function_url'
    ),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-turn-rotator-secret', (
        select decrypted_secret
        from vault.decrypted_secrets
        where name = 'vyom_turn_rotator_secret'
      )
    ),
    body := '{"action":"rotate"}'::jsonb,
    timeout_milliseconds := 45000
  );
  $$
);
```

Run one rotation to warm the cache, then wait at least two minutes before
testing relay connectivity. `pg_net` requests are asynchronous. Inspect
`cron.job_run_details` for scheduler failures and
`net._http_response` for the HTTP result; alert if the function's
`turn_credential_rotation_control.last_success_at` is more than 36 hours old or
`consecutive_failures` is nonzero:

```sql
select last_attempted_at, last_success_at, last_failure_at,
       consecutive_failures, last_error_code
from public.turn_credential_rotation_control;
```

If there is no sufficiently long-lived cached credential, the authenticated
TURN endpoint returns HTTP 503; it does not create one during call setup.
Flutter reports TURN unavailable and tries the configured public STUN servers.
STUN-only calls can fail on restrictive NATs or mobile networks. Verify actual
TURN relay selection using the call screen's network-route status.

## FCM incoming-call setup

The app registers the authenticated device's FCM token through a user-bound
RPC. Tokens are not readable by normal users. The authenticated notification
Edge Function checks that the caller owns the still-ringing call, claims one
dispatch per call, and sends a small, short-lived, high-priority FCM data
message. The Android background handler displays a local notification; tapping
it opens the existing incoming-call accept/decline dialog. A cancellation data
message attempts to dismiss that notification.

Create a Firebase service account with only the Firebase Cloud Messaging API
permission needed to send messages, then store its JSON in the Supabase
Dashboard under Edge Function secrets as `FIREBASE_SERVICE_ACCOUNT_JSON`.
Do not commit the service-account JSON or paste it into source. Deploy the
authenticated function with gateway JWT verification enabled:

```powershell
supabase functions deploy send-incoming-call-notification
```

Android 13+ notification permission is requested after a user signs in. If the
user denies it, incoming-call notifications are unavailable on that device;
foreground Supabase call handling remains available. Android may defer
background delivery because of force-stop, battery restrictions, OEM behavior,
or connectivity. A normal notification is used—no restricted full-screen
intent is requested. FCM cannot guarantee delivery to a force-stopped app.

## Run and verify locally

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter run
```

Test with two authenticated Android accounts on separate devices and different
networks. Verify voice/video, accept/reject/cancel/end, incoming notification
while foregrounded/backgrounded, notification tap, mute, camera controls,
speaker/Bluetooth routing, route status (direct vs TURN relay), network
switching/reconnection, screen lock, and the three-hour server deadline.
Relay-only testing and real-device audio/video testing are deployment checks;
a successful build does not verify them.

## Limitations and manual checks

- Supabase migrations and Edge Functions still require the operator to review
  the target project and apply/deploy them. No live Supabase project was
  changed.
- Metered secrets, Metered plan availability, scheduled jobs, Vault values,
  Firebase service-account secrets, and Firebase project settings require
  operator configuration. No provider credential or service-account key is
  included in the repository.
- A Git repository is not initialized in this workspace. Initialize Git and
  review the working tree before making further changes or publishing.
- No blocked-user schema was found in the checked migrations, so call creation
  cannot currently enforce a block relationship that the project does not
  expose.
- FCM is Android-only here. iOS APNs setup, CallKit/full-screen call UI,
  guaranteed background delivery, notification dismissal after force-stop,
  and real-device testing remain platform/deployment work.
- Public STUN does not guarantee connectivity. TURN relay traffic may incur
  provider usage or bandwidth costs; check the selected Metered plan and its
  current terms before production use.
