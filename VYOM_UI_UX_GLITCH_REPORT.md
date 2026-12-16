# VYOM — UI/UX & Glitch Audit Report

**Audit Date:** December 7, 2026  
**Note:** Visual overflow, keyboard overlap, and rendering on physical screen sizes require real-device verification.

---

## 1. Confirmed UI/UX Glitches & Lifecycle Defects

1. **Dead Callbacks (`P1-13`):**
   - `lib/features/onboarding/screens/step01_account_setup_screen.dart:393, 401` — `onLinkTap: () {}` on Terms of Service and Privacy Policy links.
   - `lib/features/help/screens/help_center_screen.dart:93-106, 135-156` (`NEW-04`) — FAQ `_searchController` has no `onChanged`/listener; support modal does not submit to any backend.
2. **Controller Memory Leaks (`P1-14`, `NEW-01`):**
   - `lib/features/vibe/screens/vibe_screen.dart:944` (`commentCtrl` in `_openCommentsSheet`).
   - `lib/features/onboarding/screens/step11_photos_screen.dart:296` (`captionController` in `_editPhotoOptions`).
   - `lib/features/profile/screens/profile_screen.dart:323, 326` (`titleCtrl`, `contentCtrl` in `_handlePostAction`).
3. **Missing `mounted` Checks Before `setState` After `await` (`NEW-02`):**
   - `selfie_verification_screen.dart:52`, `create_post_screen.dart:82`, `travel_mode_screen.dart:485`, `step11_photos_screen.dart:127`, `profile_screen.dart:223`, `vibe_screen.dart:178`.
4. **Hardcoded Light-Mode Colors Breaking Dark Theme (`NEW-03`, `P2-17`):**
   - `subscription_tiers_screen.dart:104,155`, `selfie_verification_screen.dart:255`, `email_auth_bottom_sheet.dart:361,402,457`, `create_post_screen.dart:243,261`, `community_hero_section.dart:181`, `question_before_like_screen.dart:110`, `speed_dating_screen.dart:349,520`, `concierge_screen.dart:204`, `help_center_screen.dart:141`, `create_profile_wizard_screen.dart:503`, `step06_interests_screen.dart:225`, `step11_photos_screen.dart:207,300`, `step13_prompts_screen.dart:148`, `public_profile_view_screen.dart:760`, `follow_list_sheet.dart:19`, `report_user_screen.dart:237,311`, `universal_search_screen.dart:391`, `video_upload_screen.dart:134,160,273`, `ai_chat_assistant_screen.dart:302`, `ai_profile_optimizer_screen.dart:244`.
5. **Non-Virtualized Nested Lists (`shrinkWrap: true` + `NeverScrollableScrollPhysics()`, `P2-26`):**
   - `chats_screen.dart:369-370`, `community_feed_section.dart:53-54`, `post_date_debrief_screen.dart:168-169`, `step11_photos_screen.dart:536-537`, `profile_detail_screen.dart:1406-1407`, `profile_management_screen.dart:86-87`, `public_profile_view_screen.dart:952-953`.
6. **Bypassed Image Caching (`Image.network` instead of `VyomNetworkImage`, `P2-26`):**
   - `welcome_screen.dart:386,459`, `community_header.dart:200`, `date_vault_screen.dart:62`, `post_date_debrief_screen.dart:120`, `date_journal_screen.dart:231`, `step16_preview_screen.dart:158`, `match_comparison_screen.dart:121,168`, `virtual_date_home_screen.dart:236`.
7. **Swallowed Exceptions & Misleading Empty States (`P1-15`):**
   - `profile_screen.dart:176`, `vibe_screen.dart:650-655`, `community_screen.dart:184`, `vyom_ai_screen.dart:114`, `double_date_screen.dart:47`, `mystery_match_screen.dart:52`, `main_shell.dart:364`.
