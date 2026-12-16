import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_service.dart';
import 'database_service.dart';

class LocationService {
  LocationService._();

  static final LocationService instance = LocationService._();

  static const double nearbyRadiusKm = 50;
  static const String _permissionPromptedKey = 'nearby_location_prompted';
  static const String _settingsPromptedKey =
      'nearby_location_settings_prompted';

  bool _nearbyDiscoveryAvailable = false;

  static double? coarseCoordinate(double value, {required double limit}) {
    if (!value.isFinite || value < -limit || value > limit) return null;
    return double.parse(value.toStringAsFixed(2));
  }

  Future<bool> captureAfterAuthentication(BuildContext context) async {
    _nearbyDiscoveryAvailable = false;
    if (!AuthService.instance.isAuthenticated) return false;

    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        await DatabaseService.instance.clearDiscoveryLocation();
        return false;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        final preferences = await SharedPreferences.getInstance();
        if (preferences.getBool(_permissionPromptedKey) == true) {
          await DatabaseService.instance.clearDiscoveryLocation();
          return false;
        }
        await preferences.setBool(_permissionPromptedKey, true);
        if (!context.mounted) return false;
        final consented = await _showLocationRationale(context);
        if (!consented || !context.mounted) {
          await DatabaseService.instance.clearDiscoveryLocation();
          return false;
        }
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        if (!context.mounted) return false;
        await _showLocationSettingsPrompt(context);
        if (!context.mounted) return false;
        permission = await Geolocator.checkPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        await DatabaseService.instance.clearDiscoveryLocation();
        return false;
      }
      await (await SharedPreferences.getInstance()).setBool(
        _permissionPromptedKey,
        false,
      );
      await (await SharedPreferences.getInstance()).setBool(
        _settingsPromptedKey,
        false,
      );

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );
      final latitude = coarseCoordinate(position.latitude, limit: 90);
      final longitude = coarseCoordinate(position.longitude, limit: 180);
      if (latitude == null || longitude == null) return false;

      final saved = await DatabaseService.instance.updateDiscoveryLocation(
        latitude: latitude,
        longitude: longitude,
      );
      if (!saved) {
        debugPrint('Nearby discovery location could not be saved.');
      }
      _nearbyDiscoveryAvailable = saved;
      return saved;
    } catch (error) {
      debugPrint('Nearby discovery location unavailable: $error');
      return false;
    }
  }

  Future<bool> _showLocationRationale(BuildContext context) async {
    if (!context.mounted) return false;
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Find people and content nearby'),
            content: const Text(
              'Allow approximate location while using VYOM to discover nearby people, community posts, and Vibe videos. We use an area accurate to about 1 km, search within 50 km, and do not track you in the background. You can continue without location.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Not now'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Continue'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _showLocationSettingsPrompt(BuildContext context) async {
    final preferences = await SharedPreferences.getInstance();
    if (preferences.getBool(_settingsPromptedKey) == true || !context.mounted) {
      return;
    }
    await preferences.setBool(_settingsPromptedKey, true);
    if (!context.mounted) return;
    final openSettings = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Location permission is off'),
        content: const Text(
          'To use nearby discovery, enable location access for VYOM in your device settings. You can keep using the app without it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Open settings'),
          ),
        ],
      ),
    );
    if (openSettings == true) await openAppSettings();
  }

  bool get isNearbyDiscoveryAvailable => _nearbyDiscoveryAvailable;

  void suspendNearbyDiscovery() {
    _nearbyDiscoveryAvailable = false;
  }
}
