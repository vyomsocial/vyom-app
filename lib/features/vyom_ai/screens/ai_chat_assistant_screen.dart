import 'package:flutter/material.dart';

import '../../../core/services/ai_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';

/// Dedicated AI Chat Assistant Screen
/// Feature Module 3: VYOM AI Personal Dating Assistant
class AiChatAssistantScreen extends StatefulWidget {
  const AiChatAssistantScreen({super.key});

  @override
  State<AiChatAssistantScreen> createState() => _AiChatAssistantScreenState();
}

class _AiChatAssistantScreenState extends State<AiChatAssistantScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isTyping = false;
  bool _handledInitialPrompt = false;

  final List<Map<String, dynamic>> _messages = [
    {
      'isUser': false,
      'text': 'Welcome to VYOM AI. I am your dating wingman — ask me for conversation openers, bio polish tips, or date ideas anytime.',
      'time': 'Just now',
    },
  ];

  final List<String> _quickPrompts = [
    'Write a warm first message',
    'Polish my written prompts',
    'Suggest a great 1st date idea',
    'Analyze my conversation tone',
  ];

  @override
  void initState() {
    super.initState();
    _personalizeGreeting();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_handledInitialPrompt) return;
    _handledInitialPrompt = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    final initialPrompt = args is Map
        ? args['initialPrompt']?.toString().trim()
        : null;
    if (initialPrompt != null && initialPrompt.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sendMessage(initialPrompt);
      });
    }
  }

  Future<void> _personalizeGreeting() async {
    final profile = await DatabaseService.instance.fetchCurrentProfile();
    final name = (profile?['first_name']?.toString().trim().isNotEmpty == true)
        ? profile!['first_name'].toString().trim()
        : (profile?['full_name']?.toString().trim() ?? '');
    if (!mounted || name.isEmpty) return;
    setState(() {
      _messages[0]['text'] =
          'Hi $name! I am your VYOM AI dating wingman. Ask me for conversation openers, bio polish tips, or first date ideas anytime.';
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage(String text) {
    if (text.trim().isEmpty) return;

    setState(() {
      _messages.add({'isUser': true, 'text': text.trim(), 'time': 'Just now'});
      _isTyping = true;
    });
    _textController.clear();

    _scrollToBottom();

    // Live Vyom AI — calls Supabase Edge Function with graceful error handling
    AiService.instance
        .askWingman(prompt: text.trim())
        .then((reply) {
          if (!mounted) return;
          setState(() {
            _isTyping = false;
            _messages.add({'isUser': false, 'text': reply, 'time': 'Just now'});
          });
          _scrollToBottom();
        })
        .catchError((Object e) {
          if (!mounted) return;
          final message = e is AiServiceException
              ? e.message
              : 'Could not reach Vyom AI right now. Please try again.';
          setState(() {
            _isTyping = false;
            _messages.add({
              'isUser': false,
              'text': message,
              'time': 'Just now',
            });
          });
          _scrollToBottom();
        });
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.roseVelvetGradient,
              ),
              child: const Icon(
                Icons.auto_awesome,
                color: Colors.white,
                size: 16,
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vyom AI Wingman',
                  style: AppTextStyles.titleSm(color: textCol),
                ),
                Text(
                  'AI + clearly marked templates',
                  style: AppTextStyles.labelSm(color: accentCol),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.delete_sweep_outlined, color: subCol),
            onPressed: () {
              setState(() {
                _messages.removeRange(1, _messages.length);
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Quick Action Prompt Chips
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _quickPrompts.length,
              itemBuilder: (ctx, idx) {
                final prompt = _quickPrompts[idx];
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(prompt),
                    backgroundColor: ThemeController.cardColor(context),
                    side: BorderSide(
                      color: ThemeController.borderColor(context),
                      width: 0.8,
                    ),
                    labelStyle: AppTextStyles.labelSm(
                      color: ThemeController.accentColor(context),
                    ).copyWith(fontWeight: FontWeight.w600),
                    onPressed: () => _sendMessage(prompt),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),

          // Message Feed
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(AppDimensions.gutter),
              itemCount: _messages.length,
              itemBuilder: (ctx, idx) {
                final msg = _messages[idx];
                final isUser = msg['isUser'] as bool;
                return _buildMessageBubble(
                  text: msg['text'] as String,
                  isUser: isUser,
                  time: msg['time'] as String,
                );
              },
            ),
          ),

          // Typing Indicator
          if (_isTyping) ...[
            Padding(
              padding: const EdgeInsets.only(left: 20, bottom: 8),
              child: Row(
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Vyom AI is composing...',
                    style: AppTextStyles.labelSm(color: AppColors.primary),
                  ),
                ],
              ),
            ),
          ],

          // Input Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: ThemeController.cardColor(context),
              border: Border(
                top: BorderSide(
                  color: ThemeController.borderColor(context),
                  width: 0.8,
                ),
              ),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      style: TextStyle(
                        color: ThemeController.textColor(context),
                      ),
                      decoration: InputDecoration(
                        hintText:
                            'Ask Vyom AI for advice, openers, or dates...',
                        border: OutlineInputBorder(
                          borderRadius: AppDimensions.roundedFull,
                          borderSide: BorderSide(
                            color: ThemeController.borderColor(context),
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        fillColor: ThemeController.surfaceLow(context),
                        filled: true,
                      ),
                      onSubmitted: _sendMessage,
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.all(12),
                    ),
                    icon: const Icon(
                      Icons.arrow_upward,
                      color: Colors.white,
                      size: 20,
                    ),
                    onPressed: () => _sendMessage(_textController.text),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble({
    required String text,
    required bool isUser,
    required String time,
  }) {
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser
              ? AppColors.primary
              : Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          border: isUser
              ? null
              : Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  width: 0.8,
                ),
          boxShadow: AppDimensions.softShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser) ...[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.auto_awesome,
                    color: AppColors.primary,
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'VYOM AI',
                    style: AppTextStyles.labelCaps(color: AppColors.primary)
                        .copyWith(fontSize: 10),
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
            Text(
              text,
              style: AppTextStyles.bodySm(
                color: isUser ? Colors.white : AppColors.onSurface,
              ).copyWith(height: 1.4),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.bottomRight,
              child: Text(
                time,
                style: AppTextStyles.labelSm(
                  color: isUser ? Colors.white70 : AppColors.outline,
                ).copyWith(fontSize: 10),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
