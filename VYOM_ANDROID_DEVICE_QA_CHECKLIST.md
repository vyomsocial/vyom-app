# VYOM — Physical Android Device QA Checklist

**Status:** **NOT EXECUTED** (No physical Android devices attached in local environment)

## 1. WebRTC Calling & Network Reliability
- [ ] **Two-Device Voice Call:** Initiate, ring, accept, verify two-way audio, and hang up cleanly.
- [ ] **Two-Device Video Call:** Initiate, accept, verify local & remote video rendering, camera toggle, and hang up.
- [ ] **Different Networks & NAT/TURN Relay:** Call across separate cellular/Wi-Fi networks; verify Metered TURN relay succeeds.
- [ ] **Wi-Fi to Mobile Network Switch:** Switch network mid-call; verify ICE restart (`WebRtcCallController._scheduleIceRestart`) reconnects within 25s.
- [ ] **Bluetooth Headset Routing:** Connect/disconnect Bluetooth headset mid-call; verify `Permission.bluetoothConnect` and audio route switch.
- [ ] **App Lifecycle & Foreground Service:** Background app during active call; verify `CallForegroundService` keeps mic/camera alive and `onTaskRemoved` cleans up on swipe-kill.

## 2. FCM Notifications & Deep Links
- [ ] **Background Incoming Call:** Receive FCM push while app is backgrounded; tap notification and verify call acceptance.
- [ ] **Killed-App (Cold-Start) Incoming Call:** Receive FCM push while app is terminated; tap notification and verify `MainShell` displays incoming call dialog without lifecycle race.
- [ ] **Missed / Cancelled Call Notification:** Cancel call before answer; verify `dismiss` push cancels local notification.
- [ ] **Account Switching & Cold-Start Sign-Out:** Sign in as User A, cold-restart, sign out, sign in as User B; verify User A receives no calls and User B receives calls.
- [ ] **Google OAuth & Password Recovery Deep Links:** Complete Google Sign-In and password reset email link (`com.connect.vyom://login-callback`) on release APK.

## 3. Release APK & R8 Verification
- [ ] Install signed `app-release.apk` (`isMinifyEnabled = true`, `isShrinkResources = true`).
- [ ] Verify no R8 reflection crashes in `flutter_webrtc`, `firebase_messaging`, `supabase_flutter`, or `flutter_secure_storage`.
- [ ] Verify `keytool -printcert` matches Play Console / Google OAuth SHA-1 & SHA-256 fingerprints.
