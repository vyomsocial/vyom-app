import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/database_service.dart';
import 'ai_contracts.dart';

/// Manages explicit user consent for each VYOM AI Intelligence Program.
/// Persists locally in SharedPreferences and syncs to Supabase `social_preferences`.
class AiConsentManager {
  AiConsentManager._();
  static final AiConsentManager instance = AiConsentManager._();

  static const String _prefix = 'vyom_ai_consent_';
  bool _hydratedFromRemote = false;
  int _sessionEpoch = 0;

  /// Resets in-memory hydration state on sign-out or account switch.
  void resetSession() {
    _sessionEpoch++;
    _hydratedFromRemote = false;
  }

  Future<void> hydrateFromSupabase({bool force = false}) async {
    if (_hydratedFromRemote && !force) return;
    final epoch = _sessionEpoch;
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) return;
      final row = await client
          .from('social_preferences')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      if (row == null || epoch != _sessionEpoch) return;
      final prefs = await SharedPreferences.getInstance();
      if (epoch != _sessionEpoch) return;
      for (final id in AiProgramId.values) {
        final remoteVal = row['ai_consent_${id.name}'];
        if (remoteVal is bool) {
          await prefs.setBool('$_prefix${id.name}', remoteVal);
        }
      }
      _hydratedFromRemote = true;
    } catch (_) {
      // Best-effort hydration; local SharedPreferences remains fallback.
    }
  }

  Future<bool> hasConsent(AiProgramId programId) async {
    await hydrateFromSupabase();
    final prefs = await SharedPreferences.getInstance();
    // Default true for core non-invasive programs, explicit opt-in for behaviour/voice
    final defaultVal =
        programId != AiProgramId.behaviourLearning &&
        programId != AiProgramId.voicePersonalityAssistant;
    return prefs.getBool('$_prefix${programId.name}') ?? defaultVal;
  }

  Future<void> setConsent(AiProgramId programId, bool granted) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_prefix${programId.name}', granted);
    // Best-effort sync to Supabase personalization settings
    await DatabaseService.instance.saveSocialPreferences({
      'ai_consent_${programId.name}': granted,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<Map<AiProgramId, bool>> getAllConsents() async {
    final Map<AiProgramId, bool> result = {};
    for (final id in AiProgramId.values) {
      result[id] = await hasConsent(id);
    }
    return result;
  }
}
