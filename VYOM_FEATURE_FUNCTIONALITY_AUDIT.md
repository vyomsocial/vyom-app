# VYOM Feature Functionality Audit

| Feature | Classification | Evidence / Notes |
| :--- | :--- | :--- |
| **Theme Switching & Persistence** | Source implemented, runtime unverified | `ThemeController` + `SharedPreferences` + `VyomColorTokens` (`#326DBB` Light & Dark). |
| **Splash & Vertex Originals Attribution** | Source implemented, runtime unverified | `SplashScreen` + `SettingsScreen` updated; compiles in release build. |
| **Chat Image & Video Attachments** | Source implemented, runtime unverified | `chat-media` added to `VyomNetworkImage`, MIME detection, preview sheet, retry, orphan cleanup. |
| **Chat PDF/Document Attachments** | Partially implemented | `chat-media` bucket & `StorageMediaService.validateMedia` support `application/pdf`; `file_picker` not added due to pub timeout. |
| **Vibe Video Upload & Playback** | Source implemented, runtime unverified | Fixed `.mov` MIME (`video/quicktime`) and swallowed DB insert error; orphan cleanup added. |
| **Stories Upload & Delete** | Source implemented, runtime unverified | Fixed RLS path violation (`<uid>/story_<uuid>.<ext>`). |
| **Circle Post Creation & Media** | Source implemented, runtime unverified | Duplicate guard, validation, orphan cleanup, `#326DBB` theme tokens. |
| **Profile Avatar & Cover Upload** | Source implemented, runtime unverified | Private bucket `private-profile-media`, error SnackBars added. |
| **Date Planner & Geoapify Places** | Source implemented, live API verified | Key `3c1815c9f52c4fce93899764340b6cc4` verified via live `api.geoapify.com/v2/places` HTTP call. |
| **Account Deletion & Edge Security** | Working and tested (Node tests) | Verified via `account_deletion.test.mjs` and `security.test.mjs`. |
| **Auth, WebRTC Calling, FCM, Explore, Discover** | Source implemented, runtime unverified | Preserved intact; two-account device QA pending. |
