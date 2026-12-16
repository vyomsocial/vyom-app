import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/cards/vyom_card.dart';

class LiveDateModeScreen extends StatefulWidget {
  const LiveDateModeScreen({super.key});

  @override
  State<LiveDateModeScreen> createState() => _LiveDateModeScreenState();
}

class _LiveDateModeScreenState extends State<LiveDateModeScreen>
    with WidgetsBindingObserver {
  final _partnerController = TextEditingController();
  final _venueController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final List<Map<String, dynamic>> _contacts = [];

  bool _isLoadingContacts = true;
  String? _contactError;
  String? _selectedContactId;
  int _durationHours = 2;
  DateTime? _startedAt;
  DateTime? _plannedEndAt;
  DateTime? _lastCheckInAt;
  Timer? _timer;

  bool get _isActive => _startedAt != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadContacts();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _partnerController.dispose();
    _venueController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && _isActive) {
      setState(() {});
    }
  }

  Future<void> _loadContacts() async {
    setState(() {
      _isLoadingContacts = true;
      _contactError = null;
    });
    try {
      final contacts = await DatabaseService.instance.fetchTrustedContacts();
      if (!mounted) return;
      setState(() {
        _contacts
          ..clear()
          ..addAll(contacts);
        if (!_contacts.any(
          (contact) => contact['id']?.toString() == _selectedContactId,
        )) {
          _selectedContactId = _contacts.isEmpty
              ? null
              : _contacts.first['id']?.toString();
        }
      });
    } catch (error) {
      debugPrint('Could not load contacts for live date mode: $error');
      if (mounted) {
        setState(
          () => _contactError = 'Could not load trusted contacts. Retry or manage contacts first.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingContacts = false);
    }
  }

  void _startSession() {
    if (_formKey.currentState?.validate() != true) return;
    final contact = _selectedContact;
    if (contact == null) {
      _showMessage('Add a trusted contact before starting a safety session.');
      return;
    }
    final now = DateTime.now();
    setState(() {
      _startedAt = now;
      _plannedEndAt = now.add(Duration(hours: _durationHours));
      _lastCheckInAt = null;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && _isActive) setState(() {});
    });
  }

  void _checkIn() {
    setState(() => _lastCheckInAt = DateTime.now());
    _showMessage('Check-in recorded on this device.');
  }

  Future<void> _shareCheckIn() async {
    final contact = _selectedContact;
    final startedAt = _startedAt;
    final plannedEndAt = _plannedEndAt;
    if (contact == null || startedAt == null || plannedEndAt == null) return;
    final name = contact['name']?.toString() ?? 'trusted contact';
    final phone = contact['phone']?.toString() ?? '';
    final lastCheckIn = _lastCheckInAt == null
        ? 'No in-app check-in has been recorded yet.'
        : 'My last in-app check-in was ${_formatTime(_lastCheckInAt!)}.';
    final body =
        'I am on a date with ${_partnerController.text.trim()} at ${_venueController.text.trim()}. '
        'Started ${_formatTime(startedAt)}; planned end ${_formatTime(plannedEndAt)}. '
        '$lastCheckIn Please check in with me if you do not hear from me.';
    final uri = Uri(
      scheme: 'sms',
      path: phone,
      queryParameters: {'body': body},
    );
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        _showMessage('Could not open the messaging app for $name.');
      }
    } catch (error) {
      debugPrint('Could not open date check-in SMS: $error');
      _showMessage('Could not open the messaging app for $name.');
    }
  }

  Future<void> _callContact() async {
    final contact = _selectedContact;
    final phone = contact?['phone']?.toString() ?? '';
    if (phone.isEmpty) return;
    try {
      if (!await launchUrl(
        Uri(scheme: 'tel', path: phone),
        mode: LaunchMode.externalApplication,
      )) {
        _showMessage('Could not open the phone app.');
      }
    } catch (error) {
      debugPrint('Could not open trusted contact call: $error');
      _showMessage('Could not open the phone app.');
    }
  }

  Future<void> _endSession() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End safety session?'),
        content: const Text(
          'This clears the date details and stops the on-screen timer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep active'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('End session'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _timer?.cancel();
    setState(() {
      _startedAt = null;
      _plannedEndAt = null;
      _lastCheckInAt = null;
      _partnerController.clear();
      _venueController.clear();
    });
  }

  Map<String, dynamic>? get _selectedContact {
    for (final contact in _contacts) {
      if (contact['id']?.toString() == _selectedContactId) return contact;
    }
    return null;
  }

  String _formatTime(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Live Date Safety',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Open simulated exit call',
            icon: const Icon(Icons.phone_callback, color: AppColors.primary),
            onPressed: () =>
                Navigator.pushNamed(context, RouteNames.discreetExit),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        children: [
          _buildSafetyNotice(),
          const SizedBox(height: 16),
          if (_isActive) _buildActiveSession() else _buildSetupForm(),
        ],
      ),
    );
  }

  Widget _buildSafetyNotice() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh.withValues(alpha: 0.6),
        borderRadius: AppDimensions.roundedDefault,
        border: Border.all(color: AppColors.outlineVariant, width: 0.8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Manual safety tools only: VYOM does not track your location, listen to conversations, send automatic alerts, or contact emergency services. Check-ins and SMS are user-initiated.',
              style: AppTextStyles.labelSm(color: AppColors.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSetupForm() {
    final canStart =
        !_isLoadingContacts &&
        _contactError == null &&
        _selectedContact != null;
    return VyomCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Set up a date safety session',
              style: AppTextStyles.headlineSm(color: AppColors.onSurface),
            ),
            const SizedBox(height: 8),
            Text(
              'Keep a simple plan on screen and choose a trusted contact you can call or message.',
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _partnerController,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Date name (optional)',
                hintText: 'Name or nickname',
              ),
              validator: (value) => (value?.trim().length ?? 0) > 80
                  ? 'Use 80 characters or fewer'
                  : null,
            ),
            TextFormField(
              controller: _venueController,
              maxLength: 160,
              decoration: const InputDecoration(
                labelText: 'Venue or meeting place',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a meeting place'
                  : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _durationHours,
              decoration: const InputDecoration(
                labelText: 'Planned session length',
              ),
              items: const [
                DropdownMenuItem(value: 1, child: Text('1 hour')),
                DropdownMenuItem(value: 2, child: Text('2 hours')),
                DropdownMenuItem(value: 3, child: Text('3 hours')),
                DropdownMenuItem(value: 4, child: Text('4 hours')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _durationHours = value);
              },
            ),
            const SizedBox(height: 12),
            _buildContactSelector(),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: canStart ? _startSession : null,
              icon: const Icon(Icons.shield_outlined),
              label: const Text('Start safety session'),
            ),
            if (!_isLoadingContacts && _contacts.isEmpty)
              TextButton(
                onPressed: () => Navigator.pushNamed(
                  context,
                  RouteNames.trustedContacts,
                ).then((_) => _loadContacts()),
                child: const Text('Add a trusted contact'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactSelector() {
    if (_isLoadingContacts) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_contactError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _contactError!,
            style: AppTextStyles.bodySm(color: AppColors.error),
          ),
          TextButton.icon(
            onPressed: _loadContacts,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      );
    }
    if (_contacts.isEmpty) {
      return const InputDecorator(
        decoration: InputDecoration(labelText: 'Trusted contact'),
        child: Text('Add a trusted contact to continue'),
      );
    }
    return DropdownButtonFormField<String>(
      key: ValueKey(_selectedContactId),
      initialValue: _selectedContactId,
      decoration: const InputDecoration(labelText: 'Trusted contact'),
      items: _contacts
          .map(
            (contact) => DropdownMenuItem(
              value: contact['id']?.toString(),
              child: Text(
                '${contact['name'] ?? 'Contact'} • ${contact['phone'] ?? ''}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: (value) => setState(() => _selectedContactId = value),
    );
  }

  Widget _buildActiveSession() {
    final contact = _selectedContact;
    final plannedEndAt = _plannedEndAt!;
    final remaining = plannedEndAt.difference(DateTime.now());
    final isOverdue = remaining.isNegative;
    final countdown = isOverdue
        ? 'Planned end time passed'
        : '${remaining.inHours}h ${remaining.inMinutes.remainder(60)}m remaining';

    return Column(
      children: [
        VyomCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.shield, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Safety session active',
                      style: AppTextStyles.titleSm(color: AppColors.onSurface),
                    ),
                  ),
                  const Icon(Icons.circle, size: 10, color: Colors.green),
                ],
              ),
              const SizedBox(height: 16),
              _buildDetailRow(
                'Date',
                _partnerController.text.trim().isEmpty
                    ? 'Not specified'
                    : _partnerController.text.trim(),
              ),
              _buildDetailRow('Place', _venueController.text.trim()),
              _buildDetailRow('Started', _formatTime(_startedAt!)),
              _buildDetailRow('Planned end', _formatTime(plannedEndAt)),
              const SizedBox(height: 12),
              Text(
                countdown,
                style: AppTextStyles.titleSm(
                  color: isOverdue ? AppColors.error : AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _lastCheckInAt == null
                    ? 'No check-in recorded yet.'
                    : 'Last check-in: ${_formatTime(_lastCheckInAt!)}',
                style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _checkIn,
          icon: const Icon(Icons.check_circle_outline),
          label: const Text('I am safe — record check-in'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: contact == null ? null : _shareCheckIn,
          icon: const Icon(Icons.sms_outlined),
          label: Text('Open SMS to ${contact?['name'] ?? 'trusted contact'}'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
        ),
        OutlinedButton.icon(
          onPressed: contact == null ? null : _callContact,
          icon: const Icon(Icons.call_outlined),
          label: Text('Call ${contact?['name'] ?? 'trusted contact'}'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () =>
              Navigator.pushNamed(context, RouteNames.discreetExit),
          icon: const Icon(Icons.phone_callback),
          label: const Text('Open simulated exit call'),
        ),
        TextButton(
          onPressed: _endSession,
          child: const Text('End safety session'),
        ),
        Text(
          'The timer and check-in stay on this screen only. Keep the screen open; closing the app will not trigger a reminder or alert.',
          textAlign: TextAlign.center,
          style: AppTextStyles.labelSm(color: AppColors.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: AppTextStyles.labelSm(color: AppColors.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodySm(color: AppColors.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}
