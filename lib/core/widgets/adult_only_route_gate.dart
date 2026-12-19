import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/onboarding/screens/onboarding_flow_screen.dart';
import '../routes/route_names.dart';
import '../services/auth_service.dart';
import '../utils/adult_eligibility.dart';

enum _AdultGateStatus {
  allowed,
  dobRequired,
  ageRestricted,
  guardianConsentDeclined,
  unavailable,
}

/// Defense-in-depth UI gate. Database RLS and server-side DOB validation are
/// authoritative; this gate prevents authenticated routes rendering first.
class AdultOnlyRouteGate extends StatefulWidget {
  const AdultOnlyRouteGate({
    required this.child,
    this.eligibilityOverride,
    this.requireAdultOnly = false,
    super.key,
  });

  final Widget child;
  final bool? eligibilityOverride;
  final bool requireAdultOnly;

  @override
  State<AdultOnlyRouteGate> createState() => _AdultOnlyRouteGateState();
}

class _AdultOnlyRouteGateState extends State<AdultOnlyRouteGate> {
  late Future<_AdultGateStatus> _statusFuture;

  @override
  void initState() {
    super.initState();
    _statusFuture = _loadStatus();
  }

  Future<_AdultGateStatus> _loadStatus() async {
    final eligibilityOverride = widget.eligibilityOverride;
    if (eligibilityOverride != null) {
      return eligibilityOverride
          ? _AdultGateStatus.allowed
          : _AdultGateStatus.ageRestricted;
    }

    if (!AuthService.instance.isAuthenticated) {
      return _AdultGateStatus.unavailable;
    }

    final userId = AuthService.instance.currentUser?.id;
    if (userId == null) return _AdultGateStatus.unavailable;
    try {
      final row = await Supabase.instance.client
          .from('user_profiles')
          .select('account_eligibility,parental_consent_status')
          .eq('user_id', userId)
          .maybeSingle();
      final eligibility = row?['account_eligibility']?.toString();
      if (eligibility == null) return _AdultGateStatus.dobRequired;
      if (eligibility == 'eligible_adult') return _AdultGateStatus.allowed;
      if (eligibility == 'teen_safeguarded') {
        if (widget.requireAdultOnly) return _AdultGateStatus.ageRestricted;
        switch (AdultEligibility.guardianConsentState(
          row?['parental_consent_status']?.toString(),
        )) {
          case GuardianConsentState.pending:
          case GuardianConsentState.verified:
            return _AdultGateStatus.allowed;
          case GuardianConsentState.declined:
            return _AdultGateStatus.guardianConsentDeclined;
          case GuardianConsentState.unavailable:
            return _AdultGateStatus.unavailable;
        }
      }
      return _AdultGateStatus.ageRestricted;
    } catch (error) {
      debugPrint('Server age eligibility lookup failed: $error');
      return _AdultGateStatus.unavailable;
    }
  }

  void _retry() {
    setState(() => _statusFuture = _loadStatus());
  }

  Future<void> _signOut() async {
    try {
      await AuthService.instance.signOut();
      if (!mounted) return;
      Navigator.of(context)
          .pushNamedAndRemoveUntil(RouteNames.welcome, (_) => false);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not sign out. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_AdultGateStatus>(
      future: _statusFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        switch (snapshot.data) {
          case _AdultGateStatus.allowed:
            return widget.child;
          case _AdultGateStatus.dobRequired:
            return const OnboardingFlowScreen(initialStep: 2);
          case _AdultGateStatus.ageRestricted:
            return _AgeRestrictedScreen(onSignOut: () => _signOut());
          case _AdultGateStatus.guardianConsentDeclined:
            return _GuardianConsentDeclinedScreen(onSignOut: () => _signOut());
          case _AdultGateStatus.unavailable:
          case null:
            return _EligibilityUnavailableScreen(onRetry: _retry);
        }
      },
    );
  }
}

class _GuardianConsentDeclinedScreen extends StatelessWidget {
  const _GuardianConsentDeclinedScreen({required this.onSignOut});

  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.family_restroom_rounded, size: 44),
                const SizedBox(height: 16),
                Text(
                  'Guardian consent was declined.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Access is paused. Contact Support if you believe this is incorrect.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                TextButton.icon(
                  onPressed: () =>
                      Navigator.of(context).pushNamed(RouteNames.helpCenter),
                  icon: const Icon(Icons.support_agent_rounded),
                  label: const Text('Open Support & HelpDesk'),
                ),
                FilledButton(
                  onPressed: onSignOut,
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AgeRestrictedScreen extends StatelessWidget {
  const _AgeRestrictedScreen({required this.onSignOut});

  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 44),
                const SizedBox(height: 16),
                const Text(
                  'This feature is restricted by VYOM age eligibility rules.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Users under 12 cannot create VYOM accounts, and Teen Mode (12–17) '
                  'accounts cannot access adult dating or romantic matching features.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                TextButton.icon(
                  onPressed: () =>
                      Navigator.of(context).pushNamed(RouteNames.helpCenter),
                  icon: const Icon(Icons.support_agent_rounded),
                  label: const Text('Open Support & HelpDesk'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: onSignOut,
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EligibilityUnavailableScreen extends StatelessWidget {
  const _EligibilityUnavailableScreen({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'VYOM could not verify your age eligibility. Connect to the '
                  'internet and try again.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: onRetry, child: const Text('Retry')),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () =>
                      Navigator.of(context).pushNamed(RouteNames.helpCenter),
                  icon: const Icon(Icons.support_agent_rounded),
                  label: const Text('Open Support & HelpDesk'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
