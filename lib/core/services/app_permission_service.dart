import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';

/// Centralized Permission Manager for VYOM.
/// Requests permissions transparently during signup/onboarding and just-in-time
/// when specific features (Camera, Microphone, Location, Gallery) are used.
class AppPermissionService {
  AppPermissionService._();
  static final AppPermissionService instance = AppPermissionService._();

  static const String _signupPromptShownKey =
      'vyom_signup_permissions_prompted';

  /// Shows a transparent permission overview sheet once after signup/onboarding
  /// so users can grant Location, Camera, and Microphone permissions upfront
  /// or choose to grant them later when using each feature.
  Future<void> promptSignupPermissionsIfNeeded(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_signupPromptShownKey) == true) return;
      await prefs.setBool(_signupPromptShownKey, true);
    } catch (_) {
      return;
    }

    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFF0F4),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Permissions & Privacy Promise',
                      style: AppTextStyles.titleSm(color: AppColors.onSurface)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'VYOM only requests permissions needed for core features. We never misuse your data and we never sell your personal information to anyone.',
                style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              const _PermissionInfoTile(
                icon: Icons.location_on_outlined,
                title: 'Approximate Location',
                subtitle: 'Find nearby matches and real Date Planner venues.',
              ),
              const _PermissionInfoTile(
                icon: Icons.camera_alt_outlined,
                title: 'Camera',
                subtitle: 'Selfie/video verification and video calls.',
              ),
              const _PermissionInfoTile(
                icon: Icons.mic_none_rounded,
                title: 'Microphone',
                subtitle: 'Voice & video calls and verification.',
              ),
              const _PermissionInfoTile(
                icon: Icons.photo_library_outlined,
                title: 'Gallery / Photos',
                subtitle: 'Only accesses photos/videos you pick for profile, posts, or chat.',
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppDimensions.roundedFull,
                  ),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await requestCorePermissions();
                },
                child: const Text('Allow Essential Permissions'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Not Now (Ask When Needed)'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Requests Location, Camera, Microphone, and Notification permissions together.
  Future<void> requestCorePermissions() async {
    try {
      await [
        Permission.locationWhenInUse,
        Permission.camera,
        Permission.microphone,
        Permission.notification,
      ].request();
    } catch (e) {
      debugPrint('Permission batch request notice: $e');
    }
  }

  /// Ensures Camera permission is granted before opening camera features.
  Future<bool> ensureCameraPermission(BuildContext context) async {
    return _ensurePermission(
      context,
      permission: Permission.camera,
      title: 'Camera Permission Needed',
      rationale: 'Allow camera access to take verification selfies/videos or join video calls.',
    );
  }

  /// Ensures Microphone permission is granted before voice/video calls.
  Future<bool> ensureMicrophonePermission(BuildContext context) async {
    return _ensurePermission(
      context,
      permission: Permission.microphone,
      title: 'Microphone Permission Needed',
      rationale: 'Allow microphone access for voice and video calls.',
    );
  }

  /// Requests optional Bluetooth Connect permission on Android 12+ for call
  /// headset routing. Denial falls back gracefully to phone speaker/earpiece.
  Future<bool> requestOptionalBluetoothConnect() async {
    if (!Platform.isAndroid) return false;
    try {
      final status = await Permission.bluetoothConnect.status;
      if (status.isGranted) return true;
      if (status.isPermanentlyDenied) return false;
      final requested = await Permission.bluetoothConnect.request();
      return requested.isGranted;
    } catch (e) {
      debugPrint('Bluetooth permission request notice: $e');
      return false;
    }
  }

  /// Ensures Gallery / Photos permission on platforms that require it.
  /// Android 13+ system photo picker works without broad storage permissions,
  /// so permanentlyDenied only blocks when the OS explicitly denies picker access.
  Future<bool> ensureGalleryPermission(BuildContext context) async {
    if (!Platform.isAndroid && !Platform.isIOS) return true;
    try {
      final status = await Permission.photos.status;
      if (status.isGranted || status.isLimited) return true;
      final requested = await Permission.photos.request();
      if (requested.isGranted || requested.isLimited) return true;
      // On Android 11-12, fallback to storage if photos permission isn't applicable.
      if (Platform.isAndroid) {
        final storage = await Permission.storage.request();
        if (storage.isGranted) return true;
      }
      if (requested.isPermanentlyDenied && context.mounted) {
        await _showSettingsDialog(
          context,
          title: 'Gallery Access Needed',
          message: 'Please allow photo access in App Settings to upload profile photos, posts, or chat images.',
        );
        return false;
      }
      return true; // System photo picker can still work on Android 13+
    } catch (_) {
      return true;
    }
  }

  /// Ensures Location service + permission are enabled for Nearby / Date Planner.
  Future<bool> ensureLocationPermission(BuildContext context) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (context.mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Turn On Location'),
            content: const Text(
              'Enable device location to discover nearby people and date spots.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Geolocator.openLocationSettings();
                },
                child: const Text('Open Settings'),
              ),
            ],
          ),
        );
      }
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      if (context.mounted) {
        await _showSettingsDialog(
          context,
          title: 'Location Permission Needed',
          message: 'Location permission is disabled. Enable it in App Settings to use nearby features.',
        );
      }
      return false;
    }
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  Future<bool> _ensurePermission(
    BuildContext context, {
    required Permission permission,
    required String title,
    required String rationale,
  }) async {
    try {
      var status = await permission.status;
      if (status.isGranted) return true;
      status = await permission.request();
      if (status.isGranted) return true;
      if (status.isPermanentlyDenied && context.mounted) {
        await _showSettingsDialog(context, title: title, message: rationale);
      }
      return false;
    } catch (e) {
      debugPrint('Permission check error ($permission): $e');
      return false;
    }
  }

  Future<void> _showSettingsDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              openAppSettings();
            },
            child: const Text('Open App Settings'),
          ),
        ],
      ),
    );
  }
}

class _PermissionInfoTile extends StatelessWidget {
  const _PermissionInfoTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.titleSm(color: AppColors.onSurface)
                      .copyWith(fontSize: 13.5),
                ),
                Text(
                  subtitle,
                  style: AppTextStyles.labelSm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
