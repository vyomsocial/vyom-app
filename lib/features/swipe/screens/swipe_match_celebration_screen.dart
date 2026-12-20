import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../models/swipe_profile.dart';

class SwipeMatchCelebrationScreen extends StatelessWidget {
  const SwipeMatchCelebrationScreen({
    required this.profile,
    required this.conversationId,
    super.key,
  });

  final SwipeProfile profile;
  final String? conversationId;

  void _openChat(BuildContext context) {
    final chatId = conversationId;
    if (chatId == null || chatId.isEmpty) return;
    Navigator.pushNamed(
      context,
      RouteNames.chatConversation,
      arguments: {
        'conversationId': chatId,
        'partnerId': profile.id,
        'partnerName': profile.name,
        'partnerAvatarUrl': profile.photoUrl ?? '',
        'partnerAge': profile.age,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeController.backgroundColor(context),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 48).clamp(
                  0.0,
                  double.infinity,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: 'Close match celebration',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.favorite_rounded,
                        size: 58,
                        color: Color(0xFF326DBB),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        "It's a match!",
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              color: ThemeController.textColor(context),
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'You and ${profile.name} both liked each other.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: ThemeController.subtextColor(context),
                        ),
                      ),
                      const SizedBox(height: 26),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: SizedBox(
                          width: 220,
                          height: 280,
                          child: profile.photoUrl == null
                              ? const ColoredBox(
                                  color: Color(0xFF326DBB),
                                  child: Icon(
                                    Icons.person_rounded,
                                    size: 88,
                                    color: Colors.white,
                                  ),
                                )
                              : VyomNetworkImage(
                                  imageUrl: profile.photoUrl!,
                                  width: 220,
                                  height: 280,
                                  memCacheWidth: 440,
                                ),
                        ),
                      ),
                    ],
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed:
                              conversationId == null || conversationId!.isEmpty
                              ? null
                              : () => _openChat(context),
                          icon: const Icon(Icons.chat_bubble_outline_rounded),
                          label: const Text('Send a message'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF326DBB),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Keep discovering'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
