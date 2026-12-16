import 'dart:async';

class ChatTypingEvent {
  const ChatTypingEvent._();

  static Map<String, dynamic> encode(bool isTyping) => {'is_typing': isTyping};

  static bool? decode(Map<String, dynamic> payload) {
    if (payload.length != 1 || !payload.containsKey('is_typing')) {
      return null;
    }
    final value = payload['is_typing'];
    return value is bool ? value : null;
  }
}

class ChatTypingState {
  ChatTypingState({
    required this.onChanged,
    this.expiration = const Duration(seconds: 3),
  });

  final void Function(bool isTyping) onChanged;
  final Duration expiration;
  Timer? _timer;
  bool _isTyping = false;

  void update(bool isTyping) {
    _timer?.cancel();
    _timer = null;
    _setTyping(isTyping);
    if (isTyping) {
      _timer = Timer(expiration, reset);
    }
  }

  void reset() {
    _timer?.cancel();
    _timer = null;
    _setTyping(false);
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }

  void _setTyping(bool isTyping) {
    if (_isTyping == isTyping) return;
    _isTyping = isTyping;
    onChanged(isTyping);
  }
}
