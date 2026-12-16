import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'core/constants/app_constants.dart';
import 'core/routes/app_routes.dart';
import 'core/routes/route_names.dart';
import 'core/services/call_push_notification_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';

/// Smooth, responsive scroll physics across all lists and feeds.
class _VyomScrollBehavior extends MaterialScrollBehavior {
  const _VyomScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }
}

/// Root Application Widget for VYOM
class VyomApp extends StatelessWidget {
  const VyomApp({super.key});

  @override
  Widget build(BuildContext context) {
    final pageTransitions = PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    );

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance,
      builder: (context, themeMode, _) {
        return MaterialApp(
          navigatorKey: CallPushNotificationService.navigatorKey,
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          scrollBehavior: const _VyomScrollBehavior(),
          theme: AppTheme.lightTheme.copyWith(
            pageTransitionsTheme: pageTransitions,
          ),
          darkTheme: AppTheme.darkTheme.copyWith(
            pageTransitionsTheme: pageTransitions,
          ),
          themeMode: themeMode,
          initialRoute: RouteNames.initial,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          builder: (context, child) {
            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: child,
            );
          },
        );
      },
    );
  }
}
