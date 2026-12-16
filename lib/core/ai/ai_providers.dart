import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ai_contracts.dart';

/// OpenAI-compatible AI Provider backed by `https://omni.barg.in/v1`
/// with automatic multi-model failover and Supabase Edge fallback.
class OmniBargAiProvider implements AiProvider {
  static const String _baseUrl = String.fromEnvironment(
    'OMNI_BASE_URL',
    defaultValue: 'https://omni.barg.in/v1',
  );
  static const String _apiKey = String.fromEnvironment('OMNI_API_KEY');
  static const List<String> _models = [
    'auto/best-fast',
    'gemini-web/gemini-3.1-flash-lite',
  ];

  final SupabaseEdgeAiProvider _edgeFallback = SupabaseEdgeAiProvider();

  @override
  String get providerId => 'omni_barg_v1';

  @override
  Future<AiResult<String>> generateText({
    required String prompt,
    required String systemContext,
    required String programVersion,
  }) async {
    if (_apiKey.trim().isEmpty) {
      return _edgeFallback.generateText(
        prompt: prompt,
        systemContext: systemContext,
        programVersion: programVersion,
      );
    }

    final now = DateTime.now();
    String? lastError;

    for (final model in _models) {
      final httpClient = HttpClient();
      httpClient.connectionTimeout = const Duration(seconds: 15);
      try {
        final uri = Uri.parse('$_baseUrl/chat/completions');
        final request = await httpClient.postUrl(uri);
        request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_apiKey');
        request.add(
          utf8.encode(
            jsonEncode({
              'model': model,
              'messages': [
                if (systemContext.trim().isNotEmpty)
                  {'role': 'system', 'content': systemContext.trim()},
                {'role': 'user', 'content': prompt.trim()},
              ],
              'temperature': 0.7,
              'max_tokens': 700,
            }),
          ),
        );

        final response = await request.close().timeout(
          const Duration(seconds: 25),
        );
        final bodyStr = await response.transform(utf8.decoder).join();
        if (response.statusCode >= 200 && response.statusCode < 300) {
          final decoded = jsonDecode(bodyStr) as Map<String, dynamic>;
          final choices = decoded['choices'] as List<dynamic>?;
          final firstChoice = (choices != null && choices.isNotEmpty)
              ? choices.first as Map<String, dynamic>?
              : null;
          final messageMap = firstChoice?['message'] as Map<String, dynamic>?;
          final content = messageMap?['content']?.toString();
          if (content != null && content.trim().isNotEmpty) {
            return AiResult<String>(
              data: content.trim(),
              status: AiCapabilityStatus.active,
              providerId: providerId,
              programVersion: programVersion,
              confidence: 0.94,
              explanation: 'Generated via Omni AI ($model).',
              generatedAt: now,
            );
          }
          lastError = 'Empty response from $model';
        } else {
          lastError = 'HTTP ${response.statusCode}: $bodyStr';
        }
      } catch (e) {
        lastError = e.toString();
        debugPrint('OmniBargAiProvider ($model) error: $e');
      } finally {
        httpClient.close(force: true);
      }
    }

    // Fallback to Supabase Edge Function if all Omni models fail
    final edgeResult = await _edgeFallback.generateText(
      prompt: prompt,
      systemContext: systemContext,
      programVersion: programVersion,
    );
    if (edgeResult.isSuccess) return edgeResult;

    return AiResult<String>(
      status: AiCapabilityStatus.blockedProvider,
      providerId: providerId,
      programVersion: programVersion,
      generatedAt: now,
      explanation: 'All AI providers failed to respond.',
      errorMessage: lastError ?? edgeResult.errorMessage,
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

    try {
      final res = await client.functions.invoke(
        'ai-wingman',
        body: {'prompt': prompt, 'context': systemContext},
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
        explanation:
            'AI Edge Function could not be reached or lacks GEMINI_API_KEY.',
        errorMessage: e.toString(),
      );
    }
  }
}
