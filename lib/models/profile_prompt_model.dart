/// A user's answer to a curated profile prompt.
class ProfilePrompt {
  final String id;
  final String userId;
  final int promptId;
  final String promptText;
  final String answer;

  const ProfilePrompt({
    required this.id,
    required this.userId,
    required this.promptId,
    required this.promptText,
    required this.answer,
  });

  factory ProfilePrompt.fromJson(Map<String, dynamic> json) {
    return ProfilePrompt(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      promptId: json['prompt_id'] as int,
      promptText: json['prompt_text'] as String,
      answer: json['answer'] as String,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'prompt_id': promptId,
    'prompt_text': promptText,
    'answer': answer,
  };

  ProfilePrompt copyWith({
    String? id,
    String? userId,
    int? promptId,
    String? promptText,
    String? answer,
  }) {
    return ProfilePrompt(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      promptId: promptId ?? this.promptId,
      promptText: promptText ?? this.promptText,
      answer: answer ?? this.answer,
    );
  }
}
