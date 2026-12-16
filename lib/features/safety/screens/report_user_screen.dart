import 'package:flutter/material.dart';

import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../models/profile_model.dart';

/// Confidential Report User Screen
/// Feature Module 9: Trust, Verification and Safety
class ReportUserScreen extends StatefulWidget {
  final String reportedUserName;
  final String? reportedUserId;

  const ReportUserScreen({
    super.key,
    this.reportedUserName = 'Suspicious Profile',
    this.reportedUserId,
  });

  @override
  State<ReportUserScreen> createState() => _ReportUserScreenState();
}

class _ReportUserScreenState extends State<ReportUserScreen> {
  int _selectedReason = 0;
  bool _alsoBlock = true;
  bool _isSubmitting = false;
  bool _isLoadingCandidates = false;
  String? _candidateLoadError;
  String? _selectedReportedId;
  String _reportedUserName = '';
  String _searchText = '';
  List<ProfileModel> _candidates = [];
  final _detailsController = TextEditingController();

  static const List<String> _reasons = [
    'Harassment or bullying',
    'Grooming or inappropriate contact with a minor',
    'Sexual exploitation or solicitation',
    'Threats or violence',
    'Blackmail or sextortion',
    'Impersonation or fake identity',
    'Hate or discriminatory abuse',
    'Sharing private information',
    'Inappropriate content',
    'Spam or scam',
    'Suspected child exploitation or abuse material',
    'Other safety concern',
  ];

  @override
  void initState() {
    super.initState();
    final targetId = widget.reportedUserId?.trim();
    _selectedReportedId = targetId == null || targetId.isEmpty
        ? null
        : targetId;
    _reportedUserName = widget.reportedUserName;
    if (_selectedReportedId == null) _loadCandidates();
  }

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    setState(() {
      _isLoadingCandidates = true;
      _candidateLoadError = null;
    });
    try {
      final candidates = await DatabaseService.instance.fetchDiscoverProfiles();
      if (!mounted) return;
      setState(() => _candidates = candidates);
    } catch (error) {
      debugPrint('Could not load reportable profiles: $error');
      if (mounted) {
        setState(
          () => _candidateLoadError = 'Could not load accounts. Retry, or open the account profile and report it there.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingCandidates = false);
    }
  }

  Future<void> _submitReport() async {
    final reportedId = _selectedReportedId?.trim();
    if (reportedId == null || reportedId.isEmpty || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    try {
      final reportSubmitted = await DatabaseService.instance.submitUserReport(
        reportedUserId: reportedId,
        category: _reasons[_selectedReason],
        details: _detailsController.text.trim(),
      );

      if (!mounted) return;

      if (!reportSubmitted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not submit report. Please try again.'),
          ),
        );
        return;
      }

      final blockSucceeded =
          !_alsoBlock || await DatabaseService.instance.blockUser(reportedId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primary,
          content: Text(
            _alsoBlock && !blockSucceeded
                ? 'Report submitted, but we could not block this account. You can try blocking it from the profile menu.'
                : 'Your safety report was securely submitted.',
          ),
        ),
      );
      Navigator.pop(context, _alsoBlock && blockSucceeded);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error submitting report: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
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
          'Report Account',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Confidential Safety Report',
              style: AppTextStyles.headlineSm(color: AppColors.onSurface),
            ),
            const SizedBox(height: 4),
            Text(
              'The reported user will not see your identity in the report. VYOM retains your account details for Trust & Safety review.',
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
            if (_selectedReportedId == null) _buildAccountPicker(),
            if (_selectedReportedId != null) ...[
              const SizedBox(height: 12),
              VyomCard(
                child: Row(
                  children: [
                    const Icon(Icons.person_outline, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Reporting: $_reportedUserName',
                        style: AppTextStyles.bodySm(color: AppColors.onSurface),
                      ),
                    ),
                    if (widget.reportedUserId?.trim().isNotEmpty != true)
                      TextButton(
                        onPressed: () => setState(() {
                          _selectedReportedId = null;
                          _reportedUserName = '';
                        }),
                        child: const Text('Change'),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),

            Text(
              'PRIMARY REASON',
              style: AppTextStyles.labelCaps(color: AppColors.primary),
            ),
            const SizedBox(height: 8),

            VyomCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: List.generate(_reasons.length, (idx) {
                  final isSelected = _selectedReason == idx;
                  return Material(
                    color: Colors.transparent,
                    child: ListTile(
                      leading: Icon(
                        isSelected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.outline,
                      ),
                      title: Text(
                        _reasons[idx],
                        style: AppTextStyles.bodySm(color: AppColors.onSurface),
                      ),
                      onTap: () => setState(() => _selectedReason = idx),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 16),

            Text(
              'ADDITIONAL CONTEXT (OPTIONAL)',
              style: AppTextStyles.labelCaps(color: AppColors.primary),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _detailsController,
              maxLines: 4,
              maxLength: 2000,
              decoration: InputDecoration(
                hintText: 'Describe what happened and add relevant context...',
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
                border: OutlineInputBorder(
                  borderRadius: AppDimensions.roundedDefault,
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            VyomCard(
              child: Material(
                color: Colors.transparent,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.primary,
                  title: Text(
                    'Also Block $_reportedUserName',
                    style: AppTextStyles.bodySm(color: AppColors.onSurface)
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'They will not be able to see your profile or send messages.',
                    style: AppTextStyles.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  value: _alsoBlock,
                  onChanged: (val) => setState(() => _alsoBlock = val),
                ),
              ),
            ),
            const SizedBox(height: 24),

            PrimaryButton(
              label: _isSubmitting
                  ? 'Submitting...'
                  : 'Submit Confidential Report',
              icon: Icons.shield,
              onPressed:
                  _isSubmitting || _selectedReportedId?.isNotEmpty != true
                  ? null
                  : _submitReport,
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountPicker() {
    final query = _searchText.trim().toLowerCase();
    final matches = _candidates
        .where(
          (profile) =>
              query.isEmpty || profile.name.toLowerCase().contains(query),
        )
        .take(8)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'SELECT ACCOUNT TO REPORT',
          style: AppTextStyles.labelCaps(color: AppColors.primary),
        ),
        const SizedBox(height: 8),
        TextField(
          onChanged: (value) => setState(() => _searchText = value),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'Search discoverable members',
            filled: true,
            fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
            border: OutlineInputBorder(
              borderRadius: AppDimensions.roundedDefault,
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
        ),
        if (_isLoadingCandidates)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_candidateLoadError != null)
          TextButton.icon(
            onPressed: _loadCandidates,
            icon: const Icon(Icons.refresh),
            label: Text(_candidateLoadError!),
          )
        else if (DatabaseService.instance.currentUserId == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Sign in to search accounts and submit a report.',
              style: AppTextStyles.labelSm(color: AppColors.onSurfaceVariant),
            ),
          )
        else if (matches.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              _candidates.isEmpty
                  ? 'No discoverable accounts are available. You can also report from a member’s profile.'
                  : 'No accounts match that search.',
              style: AppTextStyles.labelSm(color: AppColors.onSurfaceVariant),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: VyomCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: matches
                    .map(
                      (profile) => Material(
                        color: Colors.transparent,
                        child: ListTile(
                          leading: profile.imageUrl.isEmpty
                              ? const CircleAvatar(
                                  child: Icon(Icons.person_outline),
                                )
                              : ClipOval(
                                  child: VyomNetworkImage(
                                    imageUrl: profile.imageUrl,
                                    width: 40,
                                    height: 40,
                                  ),
                                ),
                          title: Text(profile.name),
                          subtitle: Text(profile.location),
                          onTap: () => setState(() {
                            _selectedReportedId = profile.id;
                            _reportedUserName = profile.name;
                          }),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
      ],
    );
  }
}
