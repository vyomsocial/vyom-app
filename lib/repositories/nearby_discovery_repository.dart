import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/app_logger.dart';

/// Repository for coarse discovery location persistence in `vyom_user_locations`.
class NearbyDiscoveryRepository {
  NearbyDiscoveryRepository({this.clientProvider});

  final SupabaseClient? Function()? clientProvider;

  SupabaseClient? get _client {
    if (clientProvider != null) return clientProvider!();
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<({double latitude, double longitude})?> fetchSavedDiscoveryLocation(
    String? userId,
  ) async {
    final client = _client;
    if (client == null || userId == null) return null;
    try {
      final row = await client
          .from('vyom_user_locations')
          .select('latitude, longitude')
          .eq('user_id', userId)
          .maybeSingle();
      final lat = (row?['latitude'] as num?)?.toDouble();
      final lon = (row?['longitude'] as num?)?.toDouble();
      if (lat == null || lon == null) return null;
      return (latitude: lat, longitude: lon);
    } catch (error) {
      AppLogger.log(
        'NearbyDiscoveryRepository.fetchSavedDiscoveryLocation failed (${error.runtimeType}).',
      );
      return null;
    }
  }

  Future<bool> updateDiscoveryLocation({
    required String? userId,
    required double latitude,
    required double longitude,
  }) async {
    final client = _client;
    if (client == null || userId == null) return false;
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      return false;
    }

    final coarseLatitude = double.parse(latitude.toStringAsFixed(2));
    final coarseLongitude = double.parse(longitude.toStringAsFixed(2));
    if (!coarseLatitude.isFinite ||
        !coarseLongitude.isFinite ||
        coarseLatitude < -90 ||
        coarseLatitude > 90 ||
        coarseLongitude < -180 ||
        coarseLongitude > 180) {
      return false;
    }

    try {
      await client.from('vyom_user_locations').upsert({
        'user_id': userId,
        'latitude': coarseLatitude,
        'longitude': coarseLongitude,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id');
      return true;
    } catch (error) {
      AppLogger.log(
        'Could not update discovery location (${error.runtimeType}).',
      );
      return false;
    }
  }

  Future<bool> clearDiscoveryLocation(String? userId) async {
    final client = _client;
    if (client == null || userId == null) return false;

    try {
      await client.from('vyom_user_locations').delete().eq('user_id', userId);
      return true;
    } catch (error) {
      AppLogger.log(
        'Could not clear discovery location (${error.runtimeType}).',
      );
      return false;
    }
  }
}
