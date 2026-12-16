# VYOM — Performance & Scalability Audit

**Audit Date:** December 7, 2026  
**Scope:** State management, widget lifecycle, controller disposal, Realtime channels, polling, and query bounding.

## 1. Verified Improvements
- **Bounded Discover Fetching (`P0-02`):** `DatabaseService.fetchDiscoverProfiles` (`lib/core/services/database_service.dart:97-189`) enforces `normalizeDiscoverPageRange(limit: 20, offset: 0)` (clamped `1..50`) with `.range(page.start, page.end)`.
- **Controller Disposal (`P1-14`, `NEW-01`):**
  - `vibe_screen.dart:1131`: `commentCtrl` disposed via `.whenComplete(commentCtrl.dispose)`.
  - `step11_photos_screen.dart:386`: `captionController` disposed via `.whenComplete(captionController.dispose)`.
  - `profile_screen.dart:396-399`: `titleCtrl` and `contentCtrl` disposed in `finally`.
- **Chats Polling (`chats_screen.dart:56-62`):** 60s fallback `_refreshTimer` only fetches when `!_isRealtimeConnected`.
- **Cosmic Splash (`splash_screen.dart`):** Pauses ambient `AnimationController`s when app is backgrounded or `disableAnimations` is set, and isolates layers with `RepaintBoundary`.

## 2. Open Performance & Architecture Findings
- **`[P1-11 / P1-12]` P1 — Monolithic `DatabaseService` & No State Management (SOURCE VERIFIED):**
  - `lib/core/services/database_service.dart` is **4,968 lines** (`pubspec.yaml` has no Riverpod/Bloc/Provider), coupling Supabase queries, mapping, caching, and business logic in one singleton.
- **`[P1-19 / PERF-01]` P2 — Unfiltered `messages` Realtime Channel & Uncancelled Local Debounce (SOURCE VERIFIED):**
  - `MainShell._subscribeUnreadMessages` (`lib/features/main_shell.dart:353-372`) subscribes to `table: 'messages'` without a row filter, firing on all visible message changes, and stores `Timer? unreadDebounce` as a local variable never cancelled in `dispose()`.
- **`[PERF-02]` P3 — Silent `catch (_) {}` Blocks in `DatabaseService` (SOURCE VERIFIED):**
  - Over 20 empty `catch (_) {}` blocks in `database_service.dart` (e.g., lines `304, 315, 329, 339, 348, 640, 1021, 1060`) suppress error telemetry and return fallback/empty values.
