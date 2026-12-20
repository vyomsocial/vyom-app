import 'package:flutter/material.dart';

import '../routes/route_names.dart';
import '../services/auth_service.dart';
import '../services/guardian_consent_service.dart';

class GuardianConsentScreen extends StatefulWidget {
  const GuardianConsentScreen({this.onStatusChanged, super.key});

  final VoidCallback? onStatusChanged;

  @override
  State<GuardianConsentScreen> createState() => _GuardianConsentScreenState();
}

class _GuardianConsentScreenState extends State<GuardianConsentScreen> {
  final GuardianConsentService _service = GuardianConsentService();
  final TextEditingController _emailController = TextEditingController();

  GuardianConsentSnapshot? _snapshot;
  String? _errorMessage;
  String? _noticeMessage;
  bool _isLoading = true;
  bool _isWorking = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final snapshot = await _service.loadStatus();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        if (!_emailController.text.trim().isNotEmpty) {
          _emailController.text = snapshot.guardianEmail ?? '';
        }
        _isLoading = false;
      });
      widget.onStatusChanged?.call();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _messageFor(error);
        _isLoading = false;
      });
    }
  }

  Future<void> _updateEmail() async {
    await _runAction(() async {
      final email = _emailController.text.trim();
      await _service.updateGuardianEmail(email);
      _noticeMessage = 'Guardian email updated. Access remains restricted until the guardian approves.';
      await _refresh();
    });
  }

  Future<void> _requestConsent() async {
    await _runAction(() async {
      await _service.requestConsent();
      _noticeMessage = 'The email provider accepted the request. Delivery is not confirmed; refresh to check consent status.';
      await _refresh();
    });
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_isWorking) return;
    setState(() {
      _isWorking = true;
      _errorMessage = null;
      _noticeMessage = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _messageFor(error));
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  String _messageFor(Object error) {
    if (error is StateError) return error.message.toString();
    return 'Guardian consent could not be updated. Please retry.';
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'pending_verification':
        return 'Waiting for guardian approval';
      case 'declined':
        return 'Guardian consent was declined';
      case 'revoked':
        return 'Guardian consent was revoked';
      default:
        return 'Guardian consent is unavailable';
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Guardian consent'),
        actions: [
          IconButton(
            tooltip: 'Refresh status',
            onPressed: _isLoading || _isWorking ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading && snapshot == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Icon(Icons.family_restroom_rounded, size: 48),
                  const SizedBox(height: 16),
                  Text(
                    snapshot == null
                        ? 'Consent status could not be checked'
                        : _statusLabel(snapshot.status),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Teen social access remains disabled until a guardian explicitly approves consent using the secure email link. Entering an email does not grant consent.',
                    textAlign: TextAlign.center,
                  ),
                  if (_noticeMessage != null) ...[
                    const SizedBox(height: 16),
                    _MessageBox(
                      message: _noticeMessage!,
                      color: Theme.of(context).colorScheme.primaryContainer,
                    ),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 16),
                    _MessageBox(
                      message: _errorMessage!,
                      color: Theme.of(context).colorScheme.errorContainer,
                    ),
                  ],
                  const SizedBox(height: 28),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Parent or guardian email',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _isWorking || snapshot == null
                        ? null
                        : _updateEmail,
                    child: const Text('Update guardian email'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _isWorking || snapshot?.canRequest != true
                        ? null
                        : _requestConsent,
                    child: Text(
                      snapshot?.hasRequest == true
                          ? 'Resend guardian email'
                          : 'Send guardian email',
                    ),
                  ),
                  if ((snapshot?.cooldownSecondsRemaining ?? 0) > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      'You can request another email in ${snapshot!.cooldownSecondsRemaining} seconds.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pushNamed(RouteNames.helpCenter),
                    icon: const Icon(Icons.support_agent_rounded),
                    label: const Text('Open Support & HelpDesk'),
                  ),
                  TextButton(
                    onPressed: _isWorking
                        ? null
                        : () async {
                            try {
                              await AuthService.instance.signOut();
                              if (!context.mounted) return;
                              Navigator.of(context).pushNamedAndRemoveUntil(
                                RouteNames.welcome,
                                (_) => false,
                              );
                            } catch (_) {
                              if (!context.mounted) return;
                              setState(
                                () => _errorMessage =
                                    'Could not sign out. Please try again.',
                              );
                            }
                          },
                    child: const Text('Sign out'),
                  ),
                ],
              ),
      ),
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({required this.message, required this.color});

  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, textAlign: TextAlign.center),
    );
  }
}
