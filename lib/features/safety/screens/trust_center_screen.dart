import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/cards/vyom_card.dart';

/// VYOM Trust, Safety & Verification Center
/// Feature Module 9: Trust, Verification and Safety
class TrustCenterScreen extends StatefulWidget {
  const TrustCenterScreen({super.key});

  @override
  State<TrustCenterScreen> createState() => _TrustCenterScreenState();
}

class _TrustCenterScreenState extends State<TrustCenterScreen> {
  bool _isLoadingVerification = true;
  bool? _isVerified;
  String? _submissionStatus;
  String? _verificationError;
  late final bool _isSignedIn;

  @override
  void initState() {
    super.initState();
    _isSignedIn = DatabaseService.instance.currentUserId != null;
    _loadVerificationStatus();
  }

  Future<void> _loadVerificationStatus() async {
    setState(() {
      _isLoadingVerification = true;
      _verificationError = null;
    });
    try {
      final status = await DatabaseService.instance.fetchVerificationStatus();
      if (!mounted) return;
      setState(() {
        _isVerified = status?['is_verified'] == true;
        _submissionStatus = status?['submission_status']?.toString();
      });
    } catch (error) {
      debugPrint('Could not load verification status: $error');
      if (mounted) {
        setState(() {
          _verificationError =
              'Verification status is unavailable. Try again later.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoadingVerification = false);
    }
  }

  Future<void> _openVerification() async {
    await Navigator.pushNamed(context, RouteNames.videoVerification);
    if (mounted) await _loadVerificationStatus();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Trust & Safety Center',
          style: AppTextStyles.titleSm(
            color: ThemeController.textColor(context),
          ),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        children: [
          _buildVerificationCard(),
          const SizedBox(height: 20),

          // SafeDate Emergency Tools
          Text(
            'SAFEDATE PROTECTION SUITE',
            style: AppTextStyles.labelCaps(
              color: ThemeController.accentColor(context),
            ),
          ),
          const SizedBox(height: 8),

          VyomCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: ListTile(
                    leading: Icon(
                      Icons.phone_in_talk,
                      color: ThemeController.accentColor(context),
                    ),
                    title: Text(
                      'In-App Exit Call Simulator',
                      style: AppTextStyles.bodySm(
                        color: ThemeController.textColor(context),
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Show a simulated in-app call; no phone call is placed.',
                      style: AppTextStyles.labelSm(
                        color: ThemeController.subtextColor(context),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () =>
                        Navigator.pushNamed(context, RouteNames.discreetExit),
                  ),
                ),
                const Divider(height: 1),
                Material(
                  color: Colors.transparent,
                  child: ListTile(
                    leading: Icon(
                      Icons.contact_phone_outlined,
                      color: ThemeController.accentColor(context),
                    ),
                    title: Text(
                      'Trusted Contacts Network',
                      style: AppTextStyles.bodySm(
                        color: ThemeController.textColor(context),
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Manage contacts for calls and user-initiated SMS check-ins.',
                      style: AppTextStyles.labelSm(
                        color: ThemeController.subtextColor(context),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () => Navigator.pushNamed(
                      context,
                      RouteNames.trustedContacts,
                    ),
                  ),
                ),
                const Divider(height: 1),
                Material(
                  color: Colors.transparent,
                  child: ListTile(
                    leading: Icon(
                      Icons.shield_moon_outlined,
                      color: ThemeController.accentColor(context),
                    ),
                    title: Text(
                      'Discreet Live Date Mode',
                      style: AppTextStyles.bodySm(
                        color: ThemeController.textColor(context),
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Set up a manual date plan and send a check-in when you choose.',
                      style: AppTextStyles.labelSm(
                        color: ThemeController.subtextColor(context),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () =>
                        Navigator.pushNamed(context, RouteNames.liveDateMode),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Awareness & Guidelines
          Text(
            'EDUCATION & INTEGRITY',
            style: AppTextStyles.labelCaps(color: AppColors.primary),
          ),
          const SizedBox(height: 8),

          VyomCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: ListTile(
                    leading: Icon(
                      Icons.policy_outlined,
                      color: ThemeController.subtextColor(context),
                    ),
                    title: Text(
                      'Dating Safety & Trust Guidelines',
                      style: AppTextStyles.bodySm(
                        color: ThemeController.textColor(context),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () =>
                        Navigator.pushNamed(context, RouteNames.safety),
                  ),
                ),
                const Divider(height: 1),
                Material(
                  color: Colors.transparent,
                  child: ListTile(
                    leading: const Icon(
                      Icons.report_problem_outlined,
                      color: AppColors.error,
                    ),
                    title: Text(
                      'Report a Suspicious Account',
                      style: AppTextStyles.bodySm(color: AppColors.error)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Select an account to report, or open its profile from the app.',
                      style: AppTextStyles.labelSm(
                        color: ThemeController.subtextColor(context),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () =>
                        Navigator.pushNamed(context, RouteNames.reportUser),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text(
            'AGE-TIER & CHILD SAFETY STANDARDS',
            style: AppTextStyles.labelCaps(color: AppColors.primary),
          ),
          const SizedBox(height: 8),

          VyomCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: ListTile(
                    leading: Icon(
                      Icons.verified_user_outlined,
                      color: ThemeController.accentColor(context),
                    ),
                    title: Text(
                      'Age-Tier Policy & Child Safety Standards',
                      style: AppTextStyles.bodySm(
                        color: ThemeController.textColor(context),
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Zero-tolerance CSAM/CSAE policy, age eligibility & safety contact.',
                      style: AppTextStyles.labelSm(
                        color: ThemeController.subtextColor(context),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: _showChildSafetyStandardsDialog,
                  ),
                ),
                const Divider(height: 1),
                Material(
                  color: Colors.transparent,
                  child: ListTile(
                    leading: const Icon(
                      Icons.child_care_outlined,
                      color: AppColors.error,
                    ),
                    title: Text(
                      'Report Child Safety or Minor Account',
                      style: AppTextStyles.bodySm(color: AppColors.error)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Flag suspected underage users, grooming, or CSAM for urgent review.',
                      style: AppTextStyles.labelSm(
                        color: ThemeController.subtextColor(context),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () =>
                        Navigator.pushNamed(context, RouteNames.reportUser),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  void _showChildSafetyStandardsDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Age-Tier & Child Safety Standards'),
        content: const SingleChildScrollView(
          child: Text(
            '• VYOM is for users aged 12 and older. Ages 12–17 receive safeguarded social features only; dating, matchmaking, and dating calls are restricted to users aged 18 and older.\n\n'
            '• Zero Tolerance for CSAM/CSAE: Child sexual abuse material or child sexual exploitation and abuse is strictly prohibited. Any suspected account or content is immediately restricted, escalated for human moderation, and reported to relevant authorities as required by law.\n\n'
            '• Data Minimization & Privacy: Date of birth is stored privately for age eligibility enforcement and never displayed publicly.\n\n'
            '• Child Safety Contact: safety@vyom.app (or use Help & Support / Report Account in-app).',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildVerificationCard() {
    final title = _isVerified == true
        ? 'Verified'
        : _submissionStatus == 'pending'
        ? 'Review pending'
        : _submissionStatus == 'rejected'
        ? 'Verification needs another submission'
        : 'Not verified';
    final detail = !_isSignedIn
        ? 'Sign in to check or submit your verification status.'
        : _verificationError ??
              (_isVerified == true
                  ? 'Your account has an active VYOM verification badge.'
                  : _submissionStatus == 'pending'
                  ? 'Your video was submitted and is waiting for manual review.'
                  : 'Submit a short camera video for manual review. VYOM does not automatically verify identity.');

    final isDark = ThemeController.isDark(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF2B2138), Color(0xFF211F22)]
              : const [Color(0xFFFFF0F4), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: AppDimensions.roundedDefault,
        border: Border.all(
          color: ThemeController.accentColor(context),
          width: 1.2,
        ),
        boxShadow: AppDimensions.softShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              _isVerified == true ? Icons.verified : Icons.shield_outlined,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ACCOUNT VERIFICATION',
                  style: AppTextStyles.labelCaps(
                    color: ThemeController.accentColor(context),
                  ),
                ),
                Text(
                  _isLoadingVerification ? 'Checking status…' : title,
                  style: AppTextStyles.titleSm(
                    color: ThemeController.textColor(context),
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  detail,
                  style: AppTextStyles.labelSm(
                    color: ThemeController.subtextColor(context),
                  ),
                ),
                if (_isSignedIn &&
                    _isVerified != true &&
                    _submissionStatus != 'pending' &&
                    !_isLoadingVerification)
                  TextButton(
                    onPressed: _openVerification,
                    child: const Text('Start verification'),
                  ),
                if (_isLoadingVerification) const LinearProgressIndicator(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
