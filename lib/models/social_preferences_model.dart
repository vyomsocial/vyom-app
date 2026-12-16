/// Social preferences — connection modes the user opts into.
class SocialPreferences {
  final String userId;
  final bool friendshipEnabled;
  final bool datingEnabled;
  final bool activityPartnerEnabled;
  final bool travelCompanionEnabled;
  final bool networkingEnabled;
  final bool creativeCollabEnabled;
  final bool localCirclesEnabled;
  final bool communityEnabled;
  final bool eventParticipation;
  final bool sharedInterestConnections;

  const SocialPreferences({
    required this.userId,
    this.friendshipEnabled = false,
    this.datingEnabled = false,
    this.activityPartnerEnabled = false,
    this.travelCompanionEnabled = false,
    this.networkingEnabled = false,
    this.creativeCollabEnabled = false,
    this.localCirclesEnabled = false,
    this.communityEnabled = false,
    this.eventParticipation = false,
    this.sharedInterestConnections = false,
  });

  factory SocialPreferences.fromJson(Map<String, dynamic> json) {
    return SocialPreferences(
      userId: json['user_id'] as String,
      friendshipEnabled: json['friendship_enabled'] as bool? ?? false,
      datingEnabled: json['dating_enabled'] as bool? ?? false,
      activityPartnerEnabled:
          json['activity_partner_enabled'] as bool? ?? false,
      travelCompanionEnabled:
          json['travel_companion_enabled'] as bool? ?? false,
      networkingEnabled: json['networking_enabled'] as bool? ?? false,
      creativeCollabEnabled: json['creative_collab_enabled'] as bool? ?? false,
      localCirclesEnabled: json['local_circles_enabled'] as bool? ?? false,
      communityEnabled: json['community_enabled'] as bool? ?? false,
      eventParticipation: json['event_participation'] as bool? ?? false,
      sharedInterestConnections:
          json['shared_interest_connections'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'friendship_enabled': friendshipEnabled,
    'dating_enabled': datingEnabled,
    'activity_partner_enabled': activityPartnerEnabled,
    'travel_companion_enabled': travelCompanionEnabled,
    'networking_enabled': networkingEnabled,
    'creative_collab_enabled': creativeCollabEnabled,
    'local_circles_enabled': localCirclesEnabled,
    'community_enabled': communityEnabled,
    'event_participation': eventParticipation,
    'shared_interest_connections': sharedInterestConnections,
  };

  SocialPreferences copyWith({
    String? userId,
    bool? friendshipEnabled,
    bool? datingEnabled,
    bool? activityPartnerEnabled,
    bool? travelCompanionEnabled,
    bool? networkingEnabled,
    bool? creativeCollabEnabled,
    bool? localCirclesEnabled,
    bool? communityEnabled,
    bool? eventParticipation,
    bool? sharedInterestConnections,
  }) {
    return SocialPreferences(
      userId: userId ?? this.userId,
      friendshipEnabled: friendshipEnabled ?? this.friendshipEnabled,
      datingEnabled: datingEnabled ?? this.datingEnabled,
      activityPartnerEnabled:
          activityPartnerEnabled ?? this.activityPartnerEnabled,
      travelCompanionEnabled:
          travelCompanionEnabled ?? this.travelCompanionEnabled,
      networkingEnabled: networkingEnabled ?? this.networkingEnabled,
      creativeCollabEnabled:
          creativeCollabEnabled ?? this.creativeCollabEnabled,
      localCirclesEnabled: localCirclesEnabled ?? this.localCirclesEnabled,
      communityEnabled: communityEnabled ?? this.communityEnabled,
      eventParticipation: eventParticipation ?? this.eventParticipation,
      sharedInterestConnections:
          sharedInterestConnections ?? this.sharedInterestConnections,
    );
  }
}
