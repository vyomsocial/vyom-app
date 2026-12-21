import '../ai/ai_contracts.dart';
import '../ai/vyom_intelligence_programs.dart';

class AiServiceException implements Exception {
  final String message;

  const AiServiceException(this.message);

  @override
  String toString() => message;
}

/// VYOM AI Service — routes requests through the Central VYOM AI Core
/// (`VyomIntelligencePrograms` -> `OmniBargAiProvider` / `SupabaseEdgeAiProvider`)
/// with VYOM-specific domain context.
class AiService {
  AiService._();
  static final AiService instance = AiService._();

  static const String _vyomSystemContext =
      'You are VYOM AI, the official dating & social discovery assistant inside the VYOM app. '
      'VYOM features include: Discover (curated matches, Discovery Filters, Places Near You), '
      'Vibe (short reels & moments), Community (Circles & posts), Date Planner & Places (nearby cafes/dining/parks + chat invites), '
      'Connect Requests & Chat (public profiles allow messaging directly; private profiles require an accepted connect request), '
      'and Profile / Bio Optimizer. Answer concisely, warmly, and always stay grounded in VYOM features and dating advice.';

  /// Call Vyom AI Wingman via Central AI Core.
  Future<String> askWingman({
    required String prompt,
    String context = '',
  }) async {
    final fullContext = context.trim().isEmpty
        ? _vyomSystemContext
        : '$_vyomSystemContext\nUser/Match Context: ${context.trim()}';

    final result = await VyomIntelligencePrograms.instance
        .generateConversationCoach(prompt: prompt, partnerContext: fullContext);

    if (result.isSuccess && result.data != null && result.data!.isNotEmpty) {
      return result.data!;
    }

    final message = result.status == AiCapabilityStatus.consentRequired
        ? 'AI consent is required. Review your AI consent in Settings and try again.'
        : (result.errorMessage != null &&
                  result.errorMessage!.trim().isNotEmpty &&
                  !result.errorMessage!.contains('Supabase')
              ? result.errorMessage!.trim()
              : 'VYOM AI is unavailable right now. Please try again later.');
    throw AiServiceException(message);
  }

  /// Generate bio rewrite options via Central AI Core (P12)
  Future<List<String>> generateBioRewrites(String originalBio) async {
    final result = await VyomIntelligencePrograms.instance
        .suggestProfileImprovements(originalBio);
    if (result.isSuccess && result.data != null && result.data!.isNotEmpty) {
      return [result.data!];
    }
    final message = result.status == AiCapabilityStatus.consentRequired
        ? 'AI consent is required. Review your AI consent in Settings and try again.'
        : (result.errorMessage != null &&
                  result.errorMessage!.trim().isNotEmpty &&
                  !result.errorMessage!.contains('Supabase')
              ? result.errorMessage!.trim()
              : 'AI bio suggestions are unavailable right now. Please try again later.');
    throw AiServiceException(message);
  }
}
