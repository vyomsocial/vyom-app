import '../core/constants/asset_constants.dart';
import '../models/chat_model.dart';
import '../models/community_model.dart';
import '../models/profile_model.dart';

/// Centralized Mock Data Source
/// Extracted directly from the Google Stitch screen implementations.
class MockRepository {
  static const ProfileModel elenaProfile = ProfileModel(
    id: 'elena-vance',
    name: 'Elena Vance',
    age: 27,
    profession: 'Art Director & Yoga Enthusiast',
    location: 'London',
    imageUrl: AssetConstants.elenaPortrait,
    compatibilityMatch: 94.0,
    distanceMiles: 2.2,
    isVerified: true,
    tags: ['Art History', 'Indie Vinyl', 'Matcha Lattes', 'Philosophy'],
    whyYouMatch: 'You both share a rare depth in emotional resonance and career ambition. Elena’s love for spatial design and philosophy mirrors your intellectual curiosity, making late-night conversations effortlessly engaging.',
    bio: 'Obsessed with warm cinematic lighting, brutalist architecture, and exploring quiet city record shops on Sunday mornings.',
    zodiac: 'Libra Sun • Taurus Rising',
    emotionalResonance: 98.4,
  );

  static const ProfileModel mayaProfile = ProfileModel(
    id: 'maya-lin',
    name: 'Maya Lin',
    age: 27,
    profession: 'Architectural Designer • Indie Vinyl Lover',
    location: 'London',
    imageUrl: AssetConstants.mayaPortrait,
    compatibilityMatch: 98.0,
    distanceMiles: 1.8,
    isVerified: true,
    tags: [
      'Acoustic Jazz',
      'Espresso Martinis',
      'Mid-Century Design',
      'Urban Cycling',
    ],
    whyYouMatch: 'Vyom Neural engine detected a 98% synastry match on creative velocity, emotional equilibrium, and shared desire for curated weekend escapes.',
    bio: 'Curating vintage vinyl & unmapped hiking trails. I make a ruthless espresso martini and will definitely challenge your film takes.',
    zodiac: 'Scorpio Sun • Pisces Moon',
    emotionalResonance: 99.1,
  );

  static const List<ChatThreadModel> chatThreads = [
    ChatThreadModel(
      id: 'maya-chat',
      senderName: 'Maya Lin',
      senderAge: 27,
      avatarUrl: AssetConstants.mayaPortrait,
      lastMessage:
          "Chet Baker on a rainy night, hands down. What's your record pick?",
      timeAgo: 'Just now',
      unreadCount: 1,
      isVerified: true,
      matchPercentage: 98.0,
    ),
    ChatThreadModel(
      id: 'elena-chat',
      senderName: 'Elena Vance',
      senderAge: 27,
      avatarUrl: AssetConstants.elenaPortrait,
      lastMessage:
          'The exhibition at Tate Modern this Friday sounds incredible.',
      timeAgo: '12m ago',
      unreadCount: 2,
      isVerified: true,
      matchPercentage: 94.0,
    ),
    ChatThreadModel(
      id: 'noah-chat',
      senderName: 'Noah',
      senderAge: 30,
      avatarUrl: AssetConstants.noahPortrait,
      lastMessage:
          'Thanks for the recommendation, playlist is amazing! Adding it now.',
      timeAgo: 'Oct 12',
      unreadCount: 0,
      isVerified: true,
      matchPercentage: 89.0,
    ),
    ChatThreadModel(
      id: 'julian-chat',
      senderName: 'Julian',
      senderAge: 28,
      avatarUrl: AssetConstants.julianPortrait,
      lastMessage: "Loved your answer to the vinyl prompt. What's your top record right now?",
      timeAgo: 'Oct 8',
      unreadCount: 0,
      isVerified: true,
      matchPercentage: 92.0,
    ),
  ];

  static const List<ChatMessageModel> sampleMessages = [
    ChatMessageModel(
      id: '1',
      text: "Your vinyl collection in photo 3 looks dangerously refined. Quick test: Chet Baker on a rainy night, or Brazilian bossa nova over Sunday espresso?",
      isMe: true,
      timestamp: '9:14 PM',
    ),
    ChatMessageModel(
      id: '2',
      text: "Chet Baker on a rainy night, hands down! Especially with a smoky old fashioned in hand.",
      isMe: false,
      timestamp: '9:18 PM',
    ),
    ChatMessageModel(
      id: '3',
      text: "An immaculate choice. Have you visited the hidden listening lounge in Soho with the Japanese tube amps?",
      isMe: true,
      timestamp: '9:21 PM',
    ),
    ChatMessageModel(
      id: '4',
      text: "Wait, the one behind the vintage leather atelier? I've been dying to go! Are we going this weekend?",
      isMe: false,
      timestamp: '9:23 PM',
    ),
  ];

  static const List<CommunityCircleModel> communityCircles = [
    CommunityCircleModel(
      id: 'vinyl-club',
      name: 'The Vinyl Club',
      category: 'music',
      description:
          'Rare grooves, listening sessions & audiophile mingle nights.',
      imageUrl: AssetConstants.vinylClubVenue,
      memberCount: '1.4k members',
      activeNow: 45,
      badge: 'VIP Curated',
    ),
    CommunityCircleModel(
      id: 'urban-hikers',
      name: 'Urban Hikers London',
      category: 'fitness',
      description: 'Scenic city trails followed by artisan pub lunches and deep conversations.',
      imageUrl: AssetConstants.vinylClubVenue,
      memberCount: '2.8k members',
      activeNow: 92,
      badge: 'Weekend Excursions',
    ),
    CommunityCircleModel(
      id: 'arch-digest',
      name: 'Architectural Digest Meetup',
      category: 'art',
      description: 'Private gallery tours, brutalist walks, and structural design debates.',
      imageUrl: AssetConstants.dateLoungeVenue,
      memberCount: '950 members',
      activeNow: 18,
      badge: 'Exclusive',
    ),
  ];

  static const List<DiscussionPostModel> discussions = [
    DiscussionPostModel(
      id: 'd1',
      authorName: 'Chloe Miller',
      circleName: 'The Vinyl Club',
      timeAgo: '2h ago',
      content: "What's your ultimate Sunday morning vinyl album that instantly shifts your mood? Drop your top recommendations below 🎶",
      likes: 48,
      replies: 19,
      tag: 'Discussion',
    ),
    DiscussionPostModel(
      id: 'd2',
      authorName: 'Julian Davies',
      circleName: 'Architectural Digest',
      timeAgo: '5h ago',
      content: 'Brutalism vs. Art Deco: Which architectural movement creates better romantic atmosphere for first dates?',
      likes: 84,
      replies: 36,
      tag: 'Debate',
    ),
  ];
}
