import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/app_logger.dart';

/// Repository for Trusted Safety Contacts and User Safety Reports.
class TrustSafetyRepository {
  TrustSafetyRepository({this.clientProvider, this.currentUserIdProvider});

  final SupabaseClient? Function()? clientProvider;
  final String? Function()? currentUserIdProvider;

  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  SupabaseClient? get _client {
    if (clientProvider != null) return clientProvider!();
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  String? get _userId {
    if (currentUserIdProvider != null) return currentUserIdProvider!();
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> fetchTrustedContacts() async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null) return [];

    try {
      final response = await client
          .from('trusted_contacts')
          .select()
          .eq('user_id', uid)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      AppLogger.log('Error fetching trusted contacts (${e.runtimeType}).');
      rethrow;
    }
  }

  Future<bool> addTrustedContact({
    required String name,
    required String phone,
    required String relationship,
  }) async {
    final client = _client;
    final uid = _userId;
    final normalizedPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (client == null ||
        uid == null ||
        name.trim().isEmpty ||
        relationship.trim().isEmpty ||
        normalizedPhone.length < 7 ||
        normalizedPhone.length > 15) {
      return false;
    }

    try {
      final existing = await fetchTrustedContacts();
      if (existing.length >= 3 ||
          existing.any(
            (contact) =>
                contact['phone']?.toString().replaceAll(
                  RegExp(r'[^0-9]'),
                  '',
                ) ==
                normalizedPhone,
          )) {
        return false;
      }
      await client.from('trusted_contacts').insert({
        'user_id': uid,
        'name': name.trim(),
        'phone': phone.trim(),
        'relationship': relationship.trim(),
      });
      return true;
    } catch (e) {
      AppLogger.log('Error adding trusted contact (${e.runtimeType}).');
      return false;
    }
  }

  Future<bool> removeTrustedContact(String contactId) async {
    final client = _client;
    final uid = _userId;
    if (client == null || uid == null || contactId.trim().isEmpty) {
      return false;
    }

    try {
      final removed = await client
          .from('trusted_contacts')
          .delete()
          .eq('id', contactId)
          .eq('user_id', uid)
          .select('id');
      return (removed as List).isNotEmpty;
    } catch (error) {
      AppLogger.log('Error removing trusted contact (${error.runtimeType}).');
      return false;
    }
  }

  Future<bool> submitUserReport({
    required String reportedUserId,
    required String category,
    required String details,
  }) async {
    final client = _client;
    final uid = _userId;
    final trimmedCategory = category.trim();
    final trimmedDetails = details.trim();
    if (client == null ||
        uid == null ||
        !_uuidRegex.hasMatch(reportedUserId) ||
        reportedUserId == uid ||
        trimmedCategory.isEmpty ||
        trimmedDetails.runes.length > 2000) {
      return false;
    }
    try {
      await client.from('user_reports').insert({
        'reporter_id': uid,
        'reported_user_id': reportedUserId,
        'category': trimmedCategory,
        'details': trimmedDetails,
        'status': 'open',
      });
      return true;
    } catch (e) {
      AppLogger.log('Error submitting user report (${e.runtimeType}).');
      return false;
    }
  }
}
