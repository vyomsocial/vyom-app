import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/community/models/community_feed_post_model.dart';
import 'package:vyom/features/community/widgets/community_feed_section.dart';
import 'package:vyom/features/community/widgets/community_hero_section.dart';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('community hero fills the available screen width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: CommunityHeroSection(onExploreTap: () {}),
          ),
        ),
      ),
    );

    final hero = find.byKey(const ValueKey('community-hero'));
    expect(tester.getTopLeft(hero).dx, 0);
    expect(tester.getSize(hero).width, 390);
  });

  testWidgets('community post fills the available screen width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final post = CommunityFeedPostModel(
      id: 'community-post-1',
      authorName: 'VYOM Member',
      authorAvatar: 'https://example.test/avatar.png',
      circleName: 'Design',
      timeAgo: 'Just now',
      content: 'A thought for the community.',
      mediaUrl: 'https://example.test/post-image.png',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: CommunityFeedSection(posts: [post]),
          ),
        ),
      ),
    );

    final card = find.byKey(const ValueKey('community-post-community-post-1'));
    expect(tester.getTopLeft(card).dx, 0);
    expect(tester.getSize(card).width, 390);
    final media = find.byKey(
      const ValueKey('community-post-media-community-post-1'),
    );
    expect(tester.getSize(media).width, 390);
  });
}
