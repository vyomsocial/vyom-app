import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ai_contracts.dart';

/// Legacy wrapper preserved for symbol compatibility; routes strictly through
/// VYOM's authenticated Supabase Edge Function (`ai-wingman`).
/// Flutter never calls external LLM APIs directly.
class OmniBargAiProvider implements AiProvider {
  final SupabaseEdgeAiProvider _edgeProvider = SupabaseEdgeAiProvider();

  @override
  String get providerId => 'supabase_edge_ai_wingman';

  @override
  Future<AiResult<String>> generateText({
    required String prompt,
    required String systemContext,
    required String programVersion,
  }) {
    return _edgeProvider.generateText(
      prompt: prompt,
      systemContext: systemContext,
      programVersion: programVersion,
    );
  }
}

/// Server-side AI Provider backed by Supabase Edge Function `ai-wingman`.
/// Keeps all LLM API keys strictly on the server; never returns fake AI answers
/// when the provider is unconfigured or unreachable.
class SupabaseEdgeAiProvider implements AiProvider {
  final SupabaseClient? _clientOverride;

  SupabaseEdgeAiProvider({SupabaseClient? client}) : _clientOverride = client;

  @override
  String get providerId => 'supabase_edge_ai_wingman';

  SupabaseClient? get _client {
    if (_clientOverride != null) return _clientOverride;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static String _inferTaskCategory(String systemContext, String prompt) {
    final combined = '${systemContext.toLowerCase()} ${prompt.toLowerCase()}';
    if (combined.contains('bio') || combined.contains('profile')) {
      return 'bio_rewrite';
    }
    if (combined.contains('date') || combined.contains('venue')) {
      return 'date_plan';
    }
    if (combined.contains('icebreaker') || combined.contains('first message')) {
      return 'icebreaker';
    }
    if (combined.contains('compatib')) {
      return 'compatibility_insight';
    }
    return 'wingman_chat';
  }

  @override
  Future<AiResult<String>> generateText({
    required String prompt,
    required String systemContext,
    required String programVersion,
  }) async {
    final now = DateTime.now();
    final client = _client;
    if (client == null) {
      return AiResult<String>(
        status: AiCapabilityStatus.blockedProvider,
        providerId: providerId,
        programVersion: programVersion,
        generatedAt: now,
        explanation: 'Supabase client is not initialized.',
        errorMessage: 'AI Edge Function unavailable: Supabase not initialized.',
      );
    }

    final taskCategory = _inferTaskCategory(systemContext, prompt);
    final requestId =
        '${now.microsecondsSinceEpoch}_${prompt.hashCode.abs()}_$taskCategory';

    try {
      final res = await client.functions.invoke(
        'ai-wingman',
        body: {
          'prompt': prompt,
          'context': systemContext,
          'taskCategory': taskCategory,
          'requestId': requestId,
        },
      );
      final data = res.data;
      if (data is Map && data['error'] != null) {
        return AiResult<String>(
          status: AiCapabilityStatus.blockedProvider,
          providerId: providerId,
          programVersion: programVersion,
          generatedAt: now,
          explanation: 'Server AI provider returned an error.',
          errorMessage: data['error'].toString(),
        );
      }
      final reply = (data is Map ? data['reply']?.toString() : null) ?? '';
      if (reply.trim().isEmpty) {
        return AiResult<String>(
          status: AiCapabilityStatus.blockedProvider,
          providerId: providerId,
          programVersion: programVersion,
          generatedAt: now,
          explanation: 'Empty response from AI Edge Function.',
          errorMessage: 'AI provider returned an empty response.',
        );
      }

      return AiResult<String>(
        data: reply.trim(),
        status: AiCapabilityStatus.active,
        providerId: providerId,
        programVersion: programVersion,
        confidence: 0.9,
        explanation:
            'Generated via authenticated Supabase Edge Function `ai-wingman`.',
        generatedAt: now,
      );
    } catch (e) {
      debugPrint('SupabaseEdgeAiProvider error: $e');
      return AiResult<String>(
        status: AiCapabilityStatus.blockedProvider,
        providerId: providerId,
        programVersion: programVersion,
        generatedAt: now,
        explanation: 'AI Edge Function could not be reached.',
        errorMessage: e.toString(),
      );
    }
  }
}
