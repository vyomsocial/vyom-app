import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RemoteFeatureFlag {
  final String key;
  final bool enabled;
  final String valueText;

  const RemoteFeatureFlag({
    required this.key,
    required this.enabled,
    this.valueText = '',
  });
}

/// Central Admin-controlled feature flags & maintenance state backed by
/// `public.app_remote_config` + Supabase Realtime.
class RemoteConfigService
    extends ValueNotifier<Map<String, RemoteFeatureFlag>> {
  RemoteConfigService._() : super(const {});
  static final RemoteConfigService instance = RemoteConfigService._();

  RealtimeChannel? _channel;
  bool _initialized = false;

  bool isEnabled(String key, {bool defaultValue = true}) {
    return value[key]?.enabled ?? defaultValue;
  }

  String textValue(String key, {String defaultValue = ''}) {
    final v = value[key]?.valueText;
    return (v != null && v.isNotEmpty) ? v : defaultValue;
  }

  bool get isMaintenanceMode =>
      isEnabled('maintenance_mode', defaultValue: false);

  String get maintenanceMessage => textValue(
    'maintenance_mode',
    defaultValue:
        'VYOM is undergoing scheduled maintenance. Please check back shortly.',
  );

  String? get announcementBannerText {
    if (!isEnabled('announcement_banner', defaultValue: false)) return null;
    final text = textValue('announcement_banner').trim();
    return text.isEmpty ? null : text;
  }

  List<Map<String, String>>? get discoverHeroSlides {
    if (!isEnabled('discover_hero_slides', defaultValue: true)) return null;
    final raw = textValue('discover_hero_slides').trim();
    if (raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List || decoded.isEmpty) return null;
      return decoded
          .whereType<Map>()
          .map(
            (m) => {
              'badge': (m['badge'] ?? 'FOR YOU').toString(),
              'title1': (m['title1'] ?? '').toString(),
              'accent': (m['accent'] ?? '').toString(),
              'subtitle': (m['subtitle'] ?? '').toString(),
              'image': (m['image'] ?? '').toString(),
            },
          )
          .where((m) => m['image']!.isNotEmpty || m['title1']!.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> get _discoverSectionsMap {
    final raw = textValue('discover_sections_config').trim();
    if (raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : const {};
    } catch (_) {
      return const {};
    }
  }

  bool isDiscoverSectionEnabled(String sectionKey) {
    final entry = _discoverSectionsMap[sectionKey];
    if (entry is Map) return entry['enabled'] != false;
    return true;
  }

  String discoverSectionTitle(String sectionKey, String fallback) {
    final entry = _discoverSectionsMap[sectionKey];
    if (entry is Map) {
      final title = entry['title']?.toString().trim() ?? '';
      if (title.isNotEmpty) return title;
    }
    return fallback;
  }

  Map<String, dynamic>? discoverFeatureOverride(String routeOrKey) {
    final raw = textValue('discover_feature_overrides').trim();
    if (raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final entry = decoded[routeOrKey];
      return entry is Map ? Map<String, dynamic>.from(entry) : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await refresh();
    _subscribeRealtime();
  }

  Future<void> refresh() async {
    try {
      final client = Supabase.instance.client;
      final rows = await client
          .from('app_remote_config')
          .select('key,enabled,value_text');
      final next = <String, RemoteFeatureFlag>{};
      for (final raw in (rows as List)) {
        final map = Map<String, dynamic>.from(raw as Map);
        final key = map['key']?.toString() ?? '';
        if (key.isEmpty) continue;
        next[key] = RemoteFeatureFlag(
          key: key,
          enabled: map['enabled'] != false,
          valueText: map['value_text']?.toString() ?? '',
        );
      }
      if (next.isNotEmpty) value = next;
    } catch (e) {
      debugPrint('RemoteConfigService refresh notice: $e');
    }
  }

  void _subscribeRealtime() {
    try {
      final client = Supabase.instance.client;
      _channel ??= client
          .channel('vyom_remote_config_live')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'app_remote_config',
            callback: (_) => refresh(),
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }
}
