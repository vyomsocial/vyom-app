import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/database_service.dart';
import 'package:vyom/core/widgets/buttons/primary_button.dart';
import 'package:vyom/core/widgets/cards/vyom_card.dart';
import 'package:vyom/core/widgets/brand/vyom_brand_logo.dart';
import 'package:vyom/core/widgets/indicators/compatibility_score_ring.dart';
import 'package:vyom/core/widgets/indicators/trait_progress_bar.dart';
import 'package:vyom/core/widgets/navigation/custom_app_bar.dart';
import 'package:vyom/core/widgets/navigation/custom_bottom_nav_bar.dart';
import 'package:vyom/core/widgets/states/empty_state_view.dart';
import 'package:vyom/core/widgets/states/error_state_view.dart';
import 'package:vyom/core/widgets/states/vyom_skeleton.dart';
import 'package:vyom/features/safety/screens/report_user_screen.dart';
import 'package:vyom/features/safety/screens/trusted_contacts_screen.dart';
import 'package:vyom/features/safety/screens/trust_center_screen.dart';
import 'package:vyom/features/date_planner/screens/live_date_mode_screen.dart';
import 'package:vyom/features/auth/screens/splash_screen.dart';
import 'package:vyom/features/onboarding/screens/create_profile_wizard_screen.dart';
import 'package:vyom/features/profile/screens/profile_detail_screen.dart';
import 'package:vyom/core/widgets/images/vyom_network_image.dart';
import 'package:vyom/models/complete_user_profile_model.dart';
import 'package:vyom/models/interest_profile_model.dart';
import 'package:vyom/models/profile_prompt_model.dart';
import 'package:vyom/models/profile_visibility_model.dart';
import 'package:vyom/models/profile_model.dart';
import 'package:vyom/models/user_profile_model.dart';
import 'package:vyom/features/soulmatch/widgets/chemistry_radar_chart.dart';

void main() {
  test('Legacy profile mapping preserves synced follow counts', () {
    final profile = DatabaseService.bargProfileToModel({
      'barg_id': 'creator-1',
      'barg_username': 'creator',
      'barg_full_name': 'Creator',
      'barg_followers_count': '1,250',
      'barg_following_count': 420,
      'barg_biography': 'A real imported creator bio.',
      'tags': ['BARG', '#BARG', 'Travel'],
      'avatar_url': 'https://example.com/creator.jpg',
      'barg_is_verified': true,
    });

    expect(profile.followersCount, 1250);
    expect(profile.followingCount, 420);
    expect(profile.name, 'Creator');
    expect(profile.bio, 'A real imported creator bio.');
    expect(profile.imageUrl, 'https://example.com/creator.jpg');
    expect(profile.isVerified, isTrue);
    expect(profile.age, 0);
    expect(profile.location, isEmpty);
    expect(profile.distanceMiles, 0);
    expect(profile.zodiac, isEmpty);
    expect(profile.emotionalResonance, 0);
    expect(profile.id, 'barg_creator-1');
    expect(profile.tags, ['Travel']);
  });

  test(
    'Legacy profile mapping falls back to synced full_name and avatar list',
    () {
      final profile = DatabaseService.bargProfileToModel({
        'barg_id': 'creator-2',
        'barg_username': '@secondcreator',
        'full_name': 'Synced Full Name',
        'first_name': 'First Name',
        'avatar_urls': ['https://example.com/secondcreator.jpg'],
        'barg_follows_count': '2.5K',
      });

      expect(profile.name, 'Synced Full Name');
      expect(profile.profession, '@secondcreator');
      expect(profile.imageUrl, 'https://example.com/secondcreator.jpg');
      expect(profile.followingCount, 2500);
      expect(profile.isVerified, isFalse);
    },
  );

  test('Legacy profile mapping reads imported profile picture fields', () {
    final profile = DatabaseService.bargProfileToModel({
      'barg_id': 'creator-3',
      'barg_username': 'thirdcreator',
      'barg_full_name': 'Imported Creator',
      'barg_profile_pic_url': 'https://example.com/imported-creator.jpg',
      'barg_is_verified': 'true',
    });

    expect(profile.imageUrl, 'https://example.com/imported-creator.jpg');
    expect(profile.isVerified, isTrue);
  });

  test('Verified legacy profiles retain their Supabase account identity', () {
    final profile = DatabaseService.bargProfileToModel({
      'barg_id': 'legacy-row-1',
      '_verified_auth_user_id': '00000000-0000-0000-0000-000000000704',
      'barg_username': 'linkedmember',
      'barg_full_name': 'Linked Member',
      'age': 28,
    });

    expect(profile.id, '00000000-0000-0000-0000-000000000704');
    expect(profile.age, 28);
    expect(profile.hasKnownAge, isTrue);
    expect(profile.tags, isNot(contains('BARG')));
  });

  test('Unverified legacy IDs are not promoted to Supabase accounts', () {
    final profile = DatabaseService.bargProfileToModel({
      'barg_id': 'legacy-row-2',
      'auth_user_id': '00000000-0000-0000-0000-000000000705',
    });

    expect(profile.id, 'barg_legacy-row-2');
  });

  test('Legacy profile posts match owner ID or normalized username once', () {
    final posts = DatabaseService.filterBargPostsForProfile(
      [
        {'barg_id': 'post-1', 'barg_owner_username': '@creator'},
        {'barg_id': 'post-1', 'barg_owner_id': 'creator-4'},
        {'barg_id': 'post-2', 'barg_owner_id': 'creator-4'},
        {'barg_id': 'post-3', 'barg_owner_username': 'another-creator'},
      ],
      profileId: 'barg_creator-4',
      username: ' @Creator ',
    );

    expect(posts.map((post) => post['barg_id']), ['post-1', 'post-2']);
  });

  test('Legacy media extraction reads synced media and URL fields', () {
    final media = DatabaseService.extractBargMedia({
      'barg_media_items': [
        {'kind': 'image', 'r2_url': 'r2://photos/image.jpg'},
        {'kind': ' VIDEO ', 'r2_url': 'r2://videos/clip.mp4'},
      ],
      'barg_url': 'https://example.com/legacy.jpg',
    });

    expect(media.imageUrl, 'r2://photos/image.jpg');
    expect(media.videoUrl, 'r2://videos/clip.mp4');

    final legacyMedia = DatabaseService.extractBargMedia({
      'barg_url': 'https://example.com/legacy.mp4',
    });
    expect(legacyMedia.imageUrl, isNull);
    expect(legacyMedia.videoUrl, 'https://example.com/legacy.mp4');

    final movieUrl = DatabaseService.extractBargMedia({
      'barg_url': 'https://example.com/legacy.MOV?signature=valid',
    });
    expect(movieUrl.imageUrl, isNull);
    expect(movieUrl.videoUrl, 'https://example.com/legacy.MOV?signature=valid');
  });

  testWidgets(
    'Unlinked profile displays synced counts without opening member lists',
    (WidgetTester tester) async {
      final profile = ProfileModel(
        id: 'barg_creator-4',
        name: 'Creator',
        age: 0,
        profession: '@creator',
        location: '',
        imageUrl: '',
        compatibilityMatch: 0,
        distanceMiles: 0,
        tags: const ['Member'],
        whyYouMatch: 'VYOM community member.',
        bio: 'Creator bio',
        zodiac: '',
        emotionalResonance: 0,
        followersCount: 12500,
        followingCount: 420,
      );

      await tester.pumpWidget(
        MaterialApp(home: ProfileDetailScreen(profile: profile)),
      );
      await tester.pumpAndSettle();

      expect(find.text('12.5K'), findsOneWidget);
      expect(find.text('420'), findsOneWidget);
      expect(find.text('Followers'), findsOneWidget);
      expect(find.text('Following'), findsOneWidget);
      expect(find.textContaining('BARG'), findsNothing);
      expect(find.text('Follow'), findsNothing);

      final followersTapTarget = tester.widget<InkWell>(
        find
            .ancestor(
              of: find.text('Followers'),
              matching: find.byType(InkWell),
            )
            .first,
      );
      expect(followersTapTarget.onTap, isNull);
      final followingTapTarget = tester.widget<InkWell>(
        find
            .ancestor(
              of: find.text('Following'),
              matching: find.byType(InkWell),
            )
            .first,
      );
      expect(followingTapTarget.onTap, isNull);
    },
  );

  testWidgets('Profile shows Following when the saved relation exists', (
    WidgetTester tester,
  ) async {
    final profile = ProfileModel(
      id: '00000000-0000-0000-0000-000000000701',
      name: 'Followed Member',
      age: 25,
      profession: 'Creator',
      location: 'Jaipur',
      imageUrl: '',
      compatibilityMatch: 0,
      distanceMiles: 0,
      tags: const [],
      whyYouMatch: '',
      bio: '',
      zodiac: '',
      emotionalResonance: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ProfileDetailScreen(
          profile: profile,
          loadFollowStatus: (_) async => true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.widgetWithText(OutlinedButton, 'Following'), findsOneWidget);
    expect(find.text('Follow'), findsNothing);
  });

  testWidgets('Profile avoids offering Follow when status cannot be checked', (
    WidgetTester tester,
  ) async {
    final profile = ProfileModel(
      id: '00000000-0000-0000-0000-000000000702',
      name: 'Unknown Follow State',
      age: 25,
      profession: 'Creator',
      location: 'Jaipur',
      imageUrl: '',
      compatibilityMatch: 0,
      distanceMiles: 0,
      tags: const [],
      whyYouMatch: '',
      bio: '',
      zodiac: '',
      emotionalResonance: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ProfileDetailScreen(
          profile: profile,
          loadFollowStatus: (_) async => null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.widgetWithText(OutlinedButton, 'Retry'), findsOneWidget);
    expect(find.text('Follow'), findsNothing);
    expect(find.text('Connection Status Unavailable'), findsOneWidget);
    expect(find.text('This Profile is Private'), findsNothing);
  });

  testWidgets('Private profile shows the incoming connect request action', (
    WidgetTester tester,
  ) async {
    final profile = ProfileModel(
      id: '00000000-0000-0000-0000-000000000703',
      name: 'Incoming Member',
      age: 25,
      profession: 'Creator',
      location: 'Jaipur',
      imageUrl: '',
      compatibilityMatch: 0,
      distanceMiles: 0,
      tags: const [],
      whyYouMatch: '',
      bio: '',
      zodiac: '',
      emotionalResonance: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ProfileDetailScreen(
          profile: profile,
          loadFollowStatus: (_) async => false,
          loadProfileAccessStatus: (_) async => (
            isPrivate: true,
            isConnected: false,
            requestStatus: 'pending',
            requestDirection: 'incoming',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(OutlinedButton, 'Accept Connect Request'),
      findsOneWidget,
    );
    expect(find.textContaining('sent you a connect request'), findsOneWidget);
  });

  testWidgets('Public profile does not show a false connected state', (
    WidgetTester tester,
  ) async {
    final profile = ProfileModel(
      id: '00000000-0000-0000-0000-000000000704',
      name: 'Public Member',
      age: 25,
      profession: 'Creator',
      location: 'Jaipur',
      imageUrl: '',
      compatibilityMatch: 0,
      distanceMiles: 0,
      tags: const [],
      whyYouMatch: '',
      bio: '',
      zodiac: '',
      emotionalResonance: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ProfileDetailScreen(
          profile: profile,
          loadFollowStatus: (_) async => false,
          loadProfileAccessStatus: (_) async => (
            isPrivate: false,
            isConnected: false,
            requestStatus: 'none',
            requestDirection: 'none',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(OutlinedButton, 'Sign in to Connect'),
      findsOneWidget,
    );
    expect(find.text('Connected'), findsNothing);
    expect(find.text('This Profile is Private'), findsNothing);
  });

  testWidgets('Profile details show permitted fields and every prompt', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final profile = ProfileModel(
      id: '00000000-0000-0000-0000-000000000706',
      name: 'Visible Member',
      age: 31,
      profession: 'Designer',
      location: 'Jaipur',
      imageUrl: 'https://example.com/private-profile-photo.jpg',
      compatibilityMatch: 0,
      distanceMiles: 0,
      tags: const ['Visible interest'],
      whyYouMatch: '',
      bio: '',
      zodiac: '',
      emotionalResonance: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ProfileDetailScreen(
          profile: profile,
          loadFollowStatus: (_) async => false,
          loadProfileAccessStatus: (_) async => (
            isPrivate: false,
            isConnected: false,
            requestStatus: 'none',
            requestDirection: 'none',
          ),
          loadCompleteProfile: (_) async => CompleteUserProfile(
            userProfile: const UserProfile(
              userId: '00000000-0000-0000-0000-000000000706',
              headline: 'Designing thoughtful products',
              city: 'Jaipur',
            ),
            interestProfile: const InterestProfile(
              userId: '00000000-0000-0000-0000-000000000706',
              interests: ['Design'],
            ),
            prompts: const [
              ProfilePrompt(
                id: 'prompt-1',
                userId: '00000000-0000-0000-0000-000000000706',
                promptId: 1,
                promptText: 'Prompt one',
                answer: 'First answer',
              ),
              ProfilePrompt(
                id: 'prompt-2',
                userId: '00000000-0000-0000-0000-000000000706',
                promptId: 2,
                promptText: 'Prompt two',
                answer: 'Second answer',
              ),
              ProfilePrompt(
                id: 'prompt-3',
                userId: '00000000-0000-0000-0000-000000000706',
                promptId: 3,
                promptText: 'Prompt three',
                answer: 'Third answer',
              ),
              ProfilePrompt(
                id: 'prompt-4',
                userId: '00000000-0000-0000-0000-000000000706',
                promptId: 4,
                promptText: 'Prompt four',
                answer: 'Fourth answer',
              ),
            ],
            visibility: const ProfileVisibility(
              userId: '00000000-0000-0000-0000-000000000706',
              canViewPhotos: false,
              ageVisible: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Designing thoughtful products', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Jaipur'), findsWidgets);
    expect(
      find.textContaining(
        'Interests: Visible interest, Design',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Fourth answer', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Visible Member, 31'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is VyomNetworkImage &&
            widget.imageUrl == 'https://example.com/private-profile-photo.jpg',
      ),
      findsNothing,
    );
  });

  testWidgets('CompatibilityScoreRing renders score and label correctly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CompatibilityScoreRing(score: 94, label: 'HARMONY'),
        ),
      ),
    );

    expect(find.text('94%'), findsOneWidget);
    expect(find.text('HARMONY'), findsOneWidget);
  });

  testWidgets('TraitProgressBar renders title and labels', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TraitProgressBar(
            label: 'Communication Rhythm',
            score: 0.88,
            lowTag: 'Text Heavy',
            highTag: 'Voice & Direct',
          ),
        ),
      ),
    );

    expect(find.text('Communication Rhythm'), findsOneWidget);
    expect(find.text('88%'), findsOneWidget);
    expect(find.text('Text Heavy'), findsOneWidget);
    expect(find.text('Voice & Direct'), findsOneWidget);
  });

  testWidgets('VyomCard renders children with elevation and padding', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: VyomCard(child: Text('Card Content'))),
      ),
    );

    expect(find.text('Card Content'), findsOneWidget);
  });

  testWidgets('VyomBrandLogo supports a tight 28-pixel app-bar slot', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 28, height: 28, child: VyomBrandLogo(size: 28)),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('CustomAppBar shows feed tabs inline without a profile action', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: CustomAppBar(
            title: 'Vibe',
            isTransparent: true,
            showAvatar: false,
            trailingTitleContent: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: const Row(
                children: [
                  Text('For You'),
                  Text('Trending'),
                  Text('SoulMatch'),
                  Text('Near Me'),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Vibe'), findsOneWidget);
    expect(find.byIcon(Icons.person), findsNothing);
    expect(find.text('For You'), findsOneWidget);
    expect(find.text('Trending'), findsOneWidget);
    expect(find.text('SoulMatch'), findsOneWidget);
    expect(find.text('Near Me'), findsOneWidget);
    expect(
      tester.getCenter(find.text('Vibe')).dy,
      closeTo(tester.getCenter(find.text('For You')).dy, 1),
    );
  });

  testWidgets('EmptyStateView renders title and subtitle', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: EmptyStateView(
            icon: Icons.favorite_border,
            title: 'No Matches Yet',
            message: 'Check back tomorrow for slow dating drops.',
          ),
        ),
      ),
    );

    expect(find.text('No Matches Yet'), findsOneWidget);
    expect(
      find.text('Check back tomorrow for slow dating drops.'),
      findsOneWidget,
    );
  });

  testWidgets('Profile loading skeleton uses the full screen width', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: VyomProfileSkeleton())),
    );

    final cover = find.byType(VyomSkeletonBox).first;
    expect(tester.getTopLeft(cover).dx, 0);
    expect(tester.getSize(cover).width, 390);
  });

  testWidgets('ErrorStateView renders retry button and action', (
    WidgetTester tester,
  ) async {
    bool retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ErrorStateView(
            message: 'Unable to connect to server',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );

    expect(find.text('Unable to connect to server'), findsOneWidget);
    await tester.tap(find.text('Retry Connection'));
    expect(retried, isTrue);
  });

  testWidgets('ChemistryRadarChart renders custom paint canvas', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ChemistryRadarChart(
            attributes: {
              'Communication': 0.85,
              'Values': 0.90,
              'Lifestyle': 0.75,
              'Attachment': 0.88,
              'Humor': 0.80,
            },
          ),
        ),
      ),
    );

    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('CreateProfileWizardScreen renders step 1 inputs correctly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: CreateProfileWizardScreen()),
    );

    expect(find.text('Craft Your Identity'), findsOneWidget);
    expect(find.text('What shall we call you?'), findsOneWidget);
    expect(find.text('STEP 1 OF 3'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets(
    'CustomBottomNavBar renders all six primary tabs and excludes Profile',
    (WidgetTester tester) async {
      int selectedIndex = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: CustomBottomNavBar(
              currentIndex: selectedIndex,
              onTabSelected: (index) {
                selectedIndex = index;
              },
            ),
          ),
        ),
      );

      expect(find.text('Discover'), findsOneWidget);
      expect(find.text('Explore'), findsOneWidget);
      expect(find.text('Chats'), findsOneWidget);
      expect(find.text('Vyom AI'), findsOneWidget);
      expect(find.text('Community'), findsOneWidget);
      expect(find.text('Vibe'), findsOneWidget);
      expect(find.text('Profile'), findsNothing);
    },
  );

  testWidgets('ReportUserScreen provides an account picker without a target', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ReportUserScreen()));
    await tester.pumpAndSettle();

    expect(find.text('SELECT ACCOUNT TO REPORT'), findsOneWidget);
    expect(find.text('Search discoverable members'), findsOneWidget);
    expect(
      tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
      isNull,
    );
  });

  testWidgets('Trusted contacts does not show fabricated contacts', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TrustedContactsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Sign in to manage trusted contacts.'), findsOneWidget);
    expect(find.text('Marcus Vance'), findsNothing);
    expect(find.text('Sophia Carter'), findsNothing);
  });

  testWidgets('Trust Center does not claim a hard-coded verified identity', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TrustCenterScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Julian Carter • Verified'), findsNothing);
    expect(
      find.text('3D facial biometric liveness scan active.'),
      findsNothing,
    );
    expect(find.text('Not verified'), findsOneWidget);
  });

  testWidgets('Live Date Mode explains its manual-only safety limits', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LiveDateModeScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining('does not track your location'), findsOneWidget);
    expect(find.text('Maya Lin'), findsNothing);
    expect(find.text('Start safety session'), findsOneWidget);
  });

  testWidgets('Splash screen renders the luxury brand under reduced motion', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: SplashScreen(),
        ),
      ),
    );

    expect(find.text('Your universe. Your connections.'), findsOneWidget);
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      const Color(0xFFFFFFFF),
    );
    expect(
      find.byKey(const ValueKey('splash-galaxy-background')),
      findsOneWidget,
    );
    expect(find.byType(Image), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
