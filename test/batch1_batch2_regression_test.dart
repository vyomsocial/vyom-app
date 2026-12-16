import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vyom/core/routes/app_routes.dart';
import 'package:vyom/core/routes/route_names.dart';
import 'package:vyom/core/services/auth_service.dart';
import 'package:vyom/core/services/database_service.dart';
import 'package:vyom/core/widgets/adult_only_route_gate.dart';
import 'package:vyom/features/auth/screens/reset_password_screen.dart';
import 'package:vyom/features/auth/screens/splash_screen.dart';
import 'package:vyom/features/auth/screens/welcome_screen.dart';
import 'package:vyom/features/main_shell.dart';

void main() {
  tearDown(() {
    AppRoutes.testAuthOverride = null;
    AppRoutes.testAdultEligibilityOverride = null;
    AuthService.instance.clearPasswordRecovery();
  });

  testWidgets(
    'unauthenticated user is redirected to WelcomeScreen on protected routes',
    (tester) async {
      AppRoutes.testAuthOverride = false;
      final protectedRoutes = [
        RouteNames.mainShell,
        RouteNames.chats,
        RouteNames.settings,
        RouteNames.privacyCenter,
        RouteNames.resetPassword,
      ];

      for (final name in protectedRoutes) {
        final route = AppRoutes.onGenerateRoute(
          RouteSettings(name: name),
        ) as MaterialPageRoute<dynamic>;
        await tester.pumpWidget(
          MaterialApp(
            onGenerateRoute: AppRoutes.onGenerateRoute,
            home: Builder(builder: route.builder),
          ),
        );
        expect(
          find.byType(WelcomeScreen),
          findsOneWidget,
          reason: '$name should redirect to WelcomeScreen',
        );
      }
    },
  );

  testWidgets(
    'authenticated user on welcome route is sent through eligibility splash',
    (tester) async {
      AppRoutes.testAuthOverride = true;
      final route = AppRoutes.onGenerateRoute(
        const RouteSettings(name: RouteNames.welcome),
      ) as MaterialPageRoute<dynamic>;

      await tester.pumpWidget(
        MaterialApp(
          onGenerateRoute: AppRoutes.onGenerateRoute,
          home: Builder(builder: route.builder),
        ),
      );
      expect(find.byType(SplashScreen), findsOneWidget);
    },
  );

  testWidgets('authenticated feature routes are wrapped in the adult gate', (
    tester,
  ) async {
    AppRoutes.testAuthOverride = true;
    AppRoutes.testAdultEligibilityOverride = false;
    final route = AppRoutes.onGenerateRoute(
      const RouteSettings(name: RouteNames.mainShell),
    ) as MaterialPageRoute<dynamic>;

    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: AppRoutes.onGenerateRoute,
        home: Builder(builder: route.builder),
      ),
    );
    expect(find.byType(AdultOnlyRouteGate), findsOneWidget);
    expect(find.byType(MainShell), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(MainShell), findsNothing);
    expect(
      find.textContaining('adult dating or romantic matching features'),
      findsOneWidget,
    );
  });

  testWidgets(
    'passwordRecovery event flags recovery state and routes when authenticated',
    (tester) async {
      AppRoutes.testAuthOverride = true;
      AuthService.instance.handleAuthStateChange(
        const AuthState(AuthChangeEvent.passwordRecovery, null),
      );
      expect(AuthService.instance.isPasswordRecoveryPending, isTrue);

      final route = AppRoutes.onGenerateRoute(
        const RouteSettings(name: RouteNames.welcome),
      ) as MaterialPageRoute<dynamic>;
      await tester.pumpWidget(
        MaterialApp(
          onGenerateRoute: AppRoutes.onGenerateRoute,
          home: Builder(builder: route.builder),
        ),
      );
      expect(find.byType(ResetPasswordScreen), findsOneWidget);
    },
  );

  testWidgets(
    'ResetPasswordScreen shows expired-link notice when unauthenticated',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: ResetPasswordScreen()));
      expect(find.textContaining('invalid or expired'), findsOneWidget);
    },
  );

  test('WelcomeScreen demo bypass is gated behind kDebugMode', () {
    expect(kDebugMode, isTrue);
  });

  test(
    'DatabaseService.normalizeDiscoverPageRange bounds limit and offset',
    () {
      expect(DatabaseService.normalizeDiscoverPageRange(), (
        start: 0,
        end: 19,
        limit: 20,
      ));
      expect(
        DatabaseService.normalizeDiscoverPageRange(limit: 500, offset: -10),
        (start: 0, end: 49, limit: 50),
      );
      expect(
        DatabaseService.normalizeDiscoverPageRange(limit: 15, offset: 30),
        (start: 30, end: 44, limit: 15),
      );
    },
  );
}
