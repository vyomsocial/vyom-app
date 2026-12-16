/// Chat and Message Data Models
class ChatThreadModel {
  final String id;
  final String partnerId;
  final String senderName;
  final int senderAge;
  final String avatarUrl;
  final String lastMessage;
  final String timeAgo;
  final int unreadCount;
  final bool isVerified;
  final bool isOfficial;
  final bool isPremium;
  final double matchPercentage;
  final bool isOnline;
  final DateTime? lastSeenAt;

  const ChatThreadModel({
    required this.id,
    this.partnerId = '',
    required this.senderName,
    required this.senderAge,
    required this.avatarUrl,
    required this.lastMessage,
    required this.timeAgo,
    this.unreadCount = 0,
    this.isVerified = false,
    this.isOfficial = false,
    this.isPremium = false,
    required this.matchPercentage,
    this.isOnline = false,
    this.lastSeenAt,
  });
}

class ChatMessageModel {
  final String id;
  final String text;
  final bool isMe;
  final String timestamp;
  final bool isDelivered;

  const ChatMessageModel({
    required this.id,
    required this.text,
    required this.isMe,
    required this.timestamp,
    this.isDelivered = true,
  });
}
