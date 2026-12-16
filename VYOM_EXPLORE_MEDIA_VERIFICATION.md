# VYOM Explore Media Verification

## 1. Explore Media Retrieval & Playback Architecture
- **Images**: Rendered via `VyomNetworkImage` ([vyom_network_image.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/widgets/images/vyom_network_image.dart)), which resolves `vyom-private://` and private Supabase Storage URLs into 60-second signed URLs via `StorageMediaService.instance.resolvePlaybackUrl` and refreshes them every 40 seconds.
- **Videos**: `ExploreScreen` resolves video URLs via `StorageMediaService.instance.resolvePlaybackUrl` and initializes `VideoPlayerController.networkUrl`.
- **Blocked-User Revocation**: `VyomNetworkImage` listens to `StorageMediaService.instance.blockedUsers`, evicts cached signed images, and revokes display immediately when a user is blocked.

## 2. UI & Contrast Improvements Applied
- Replaced hardcoded light-mode colors (`0xFFFDF0F4`, `0xFF5D4D54`, `0xFF8C7D84`, `0xFFE91E63`, `AppColors.primaryRose`) in [explore_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/explore/screens/explore_screen.dart) with `context.vyomColors` tokens.
- Replaced multi-stop gradient story rings with a restrained single-brand `tokens.primary` ring and `tokens.surface` inner border.
- Fixed Dark Mode contrast on comment sheets, composer prompt, and engagement action bar.
