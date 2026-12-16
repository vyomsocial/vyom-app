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
/// with VYOM-specific domain context and clearly identified template fallbacks.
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

    final fallback = _vyomSmartFallback(prompt: prompt, context: context);
    final reason = result.status == AiCapabilityStatus.consentRequired
        ? 'AI consent is required'
        : 'VYOM AI is unavailable';
    return '$reason. Template suggestion (not AI-generated): $fallback';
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
        : 'AI bio suggestions are unavailable right now. Please try again later.';
    throw AiServiceException(message);
  }

  String _vyomSmartFallback({required String prompt, required String context}) {
    final q = prompt.toLowerCase();
    final hasMatch = context.trim().isNotEmpty;

    if (q.contains('private') || q.contains('privacy') || q.contains('lock')) {
      return 'On VYOM, you can toggle Private Profile anytime from Profile → Settings. '
          'When a profile is private, new users must send a Connect Request first — once accepted (and unless rejected), you can chat freely.';
    }
    if (q.contains('connect') ||
        q.contains('request') ||
        q.contains('message')) {
      if (q.contains('opener') ||
          q.contains('first message') ||
          q.contains('hi') ||
          q.contains('start')) {
        return hasMatch
            ? 'Try a warm, specific opener based on their profile: "Hey! Noticed your vibe on VYOM — what has been the highlight of your week so far?"'
            : 'Keep your first message light and personal: mention something from their VYOM bio or interests and ask an easy open-ended question.';
      }
      return 'In VYOM, you can send Connect Requests from Discover or a user\'s profile. '
          'Accepted requests appear in Chats, and you can manage incoming requests in Notifications.';
    }
    if (q.contains('date') ||
        q.contains('place') ||
        q.contains('cafe') ||
        q.contains('plan')) {
      return 'Use VYOM\'s Date Planner & Places (from Discover or any profile) to browse real nearby cafes, lounges, and parks, save favorites, and send a formatted date invitation directly in chat.';
    }
    if (q.contains('bio') ||
        q.contains('profile') ||
        q.contains('improve') ||
        q.contains('polish')) {
      return 'A strong VYOM bio pairs 1–2 specific interests with what kind of vibe you enjoy (e.g., "Coffee walks, indie playlists & weekend street food — looking for genuine conversations"). You can edit it anytime in Profile → Edit Profile.';
    }
    if (q.contains('vibe') ||
        q.contains('reel') ||
        q.contains('community') ||
        q.contains('circle')) {
      return 'In VYOM, explore Vibe for short video moments and Community to join Circles, post updates, like, comment, and save posts.';
    }
    if (q.contains('tone') || q.contains('reply') || q.contains('charm')) {
      return 'Keep replies balanced: match their energy, ask one curious follow-up question, and suggest a casual plan via Date Planner once the vibe clicks.';
    }
    return 'I\'m VYOM AI, your social & dating assistant! Ask me to craft a conversation opener, polish your VYOM bio, suggest a nearby date idea, or explain any VYOM feature like Connect Requests, Discovery Filters, Vibe, or Privacy.';
  }
}
