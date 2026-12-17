import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/support_ticket.dart';

class SupportTicketService {
  SupportTicketService(this._client);

  final SupabaseClient _client;

  static SupportTicketService get instance =>
      SupportTicketService(Supabase.instance.client);

  String get _userId {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in before using HelpDesk tickets.');
    }
    return userId;
  }

  Future<List<SupportTicket>> loadMyTickets() async {
    final currentUserId = _userId;
    final data = await _client
        .from('support_tickets')
        .select(
          'id,ticket_number,category,account_context,age_band,subject,message,status,priority,attachment_urls,created_at,updated_at',
        )
        .eq('user_id', currentUserId)
        .order('updated_at', ascending: false)
        .limit(50);
    return data
        .map((row) => SupportTicket.fromMap(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<SupportTicket?> loadMyTicket(String ticketId) async {
    if (ticketId.trim().isEmpty) return null;
    final currentUserId = _userId;
    final row = await _client
        .from('support_tickets')
        .select(
          'id,ticket_number,category,account_context,age_band,subject,message,status,priority,attachment_urls,created_at,updated_at',
        )
        .eq('id', ticketId)
        .eq('user_id', currentUserId)
        .maybeSingle();
    return row == null
        ? null
        : SupportTicket.fromMap(Map<String, dynamic>.from(row));
  }

  Future<void> createTicket(SupportTicketDraft draft) async {
    if (draft.subject.trim().length < 4 ||
        draft.subject.trim().length > 140 ||
        draft.message.trim().length < 10 ||
        draft.message.trim().length > 2000) {
      throw ArgumentError(
        'Enter a subject (4–140 chars) and description (10–2000 chars).',
      );
    }

    final payload = <String, dynamic>{
      'user_id': _userId,
      'subject': draft.subject.trim(),
      'category': draft.category,
      'account_context': draft.accountContext,
      'age_band': draft.ageBand,
      'priority': draft.priority,
      if (draft.attachmentUrls.isNotEmpty)
        'attachment_urls': draft.attachmentUrls,
      'message': draft.message.trim(),
    };
    try {
      await _client.from('support_tickets').insert(payload);
    } on PostgrestException catch (error) {
      if (error.code == '42703') {
        await _client.from('support_tickets').insert({
          'user_id': _userId,
          'subject': draft.subject.trim(),
          'category': draft.category,
          'account_context': draft.accountContext,
          'age_band': draft.ageBand,
          'message': draft.message.trim(),
        });
        return;
      }
      rethrow;
    }
  }

  Future<void> reopenTicket(String ticketId) async {
    await _client.rpc(
      'reopen_my_support_ticket_v1',
      params: {'p_ticket_id': ticketId},
    );
  }

  Future<List<SupportTicketMessage>> loadMessages(String ticketId) async {
    final rows = await _client
        .from('support_ticket_messages')
        .select('id,sender_type,message,created_at')
        .eq('ticket_id', ticketId)
        .order('created_at')
        .order('id');
    return rows
        .map(
          (row) => SupportTicketMessage.fromMap(Map<String, dynamic>.from(row)),
        )
        .toList(growable: false);
  }

  Future<void> reply(String ticketId, String message) async {
    final normalized = message.trim();
    if (normalized.length < 2 || normalized.length > 2000) {
      throw ArgumentError('A reply must be between 2 and 2000 characters.');
    }
    await _client.from('support_ticket_messages').insert({
      'ticket_id': ticketId,
      'sender_id': _userId,
      'sender_type': 'member',
      'message': normalized,
    });
  }
}
