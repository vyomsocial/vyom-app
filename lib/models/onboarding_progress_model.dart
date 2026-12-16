/// Tracks the user's onboarding journey step by step.
class OnboardingProgress {
  final String userId;
  final int currentStep;
  final List<int> completedSteps;

  /// 'not_started', 'in_progress', or 'completed'
  final String completionStatus;

  final DateTime lastSavedAt;

  const OnboardingProgress({
    required this.userId,
    this.currentStep = 0,
    this.completedSteps = const [],
    this.completionStatus = 'not_started',
    required this.lastSavedAt,
  });

  factory OnboardingProgress.fromJson(Map<String, dynamic> json) {
    return OnboardingProgress(
      userId: json['user_id'] as String,
      currentStep: json['current_step'] as int? ?? 0,
      completedSteps:
          (json['completed_steps'] as List<dynamic>?)
              ?.map((e) => e as int)
              .toList() ??
          const [],
      completionStatus: json['completion_status'] as String? ?? 'not_started',
      lastSavedAt: DateTime.parse(json['last_saved_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'current_step': currentStep,
    'completed_steps': completedSteps,
    'completion_status': completionStatus,
    'last_saved_at': lastSavedAt.toIso8601String(),
  };

  OnboardingProgress copyWith({
    String? userId,
    int? currentStep,
    List<int>? completedSteps,
    String? completionStatus,
    DateTime? lastSavedAt,
  }) {
    return OnboardingProgress(
      userId: userId ?? this.userId,
      currentStep: currentStep ?? this.currentStep,
      completedSteps: completedSteps ?? this.completedSteps,
      completionStatus: completionStatus ?? this.completionStatus,
      lastSavedAt: lastSavedAt ?? this.lastSavedAt,
    );
  }
}
