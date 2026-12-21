import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/services/auth_service.dart';
import 'core/services/billing_service.dart';
import 'core/services/call_push_notification_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
  runApp(const _VyomBootstrap());
}

class _VyomBootstrap extends StatefulWidget {
  const _VyomBootstrap();

  @override
  State<_VyomBootstrap> createState() => _VyomBootstrapState();
}

class _VyomBootstrapState extends State<_VyomBootstrap> {
  Object? _initializationError;
  bool _isInitializing = true;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await ThemeController.instance.init();
      await AuthService.initialize();
      await BillingService.instance.initialize();
      await CallPushNotificationService.instance.initialize();
      if (mounted) setState(() => _isInitializing = false);
    } catch (error, stackTrace) {
      debugPrint('App initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        setState(() {
          _initializationError = error;
          _isInitializing = false;
        });
      }
    }
  }

  void _retryInitialization() {
    setState(() {
      _isInitializing = true;
      _initializationError = null;
    });
    _initialize();
  }

  @override
  Widget build(BuildContext context) {
    if (_initializationError == null && !_isInitializing) {
      return const VyomApp();
    }

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeController.instance.value,
      home: Scaffold(
        backgroundColor: _isInitializing ? const Color(0xFFFFFFFF) : null,
        body: Center(
          child: _isInitializing
              ? const SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Color(0xFF326DBB),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 40),
                      const SizedBox(height: 16),
                      const Text(
                        'VYOM could not initialize sign-in services.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        kDebugMode ? _initializationError.toString() : 'Please check your internet connection and tap Retry.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _retryInitialization,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
