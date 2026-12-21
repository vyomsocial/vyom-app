import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/ai/ai_consent_manager.dart';
import '../../../core/ai/ai_contracts.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/billing_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';

/// Settings & Membership Management Screen
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  // AI consent toggles — keyed by AiProgramId
  final Map<AiProgramId, bool> _aiConsents = {};
  bool _consentsLoaded = false;
  bool _waitingForSettingsReturn = false;

  Future<void> _openDevicePermissions() async {
    LocationService.instance.suspendNearbyDiscovery();
    _waitingForSettingsReturn = true;
    final opened = await openAppSettings();
    if (!mounted) return;
    if (!opened) {
      _waitingForSettingsReturn = false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open device settings.')),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waitingForSettingsReturn) {
      _waitingForSettingsReturn = false;
      unawaited(LocationService.instance.captureAfterAuthentication(context));
    }
  }

  static const List<
    ({AiProgramId id, String label, String desc, bool defaultOn})
  >
  _consentItems = [
    (
      id: AiProgramId.adaptiveProfiling,
      label: 'Adaptive Profiling (P02)',
      desc: 'Syncs your preferences to improve discovery matches.',
      defaultOn: true,
    ),
    (
      id: AiProgramId.behaviourLearning,
      label: 'Behaviour Learning (P04)',
      desc: 'Learns from swipes to personalise recommendations.',
      defaultOn: false,
    ),
    (
      id: AiProgramId.aiDiscoveryCurator,
      label: 'AI Discovery Curator (P11)',
      desc: 'Ranks profiles by AI-computed compatibility.',
      defaultOn: true,
    ),
    (
      id: AiProgramId.voicePersonalityAssistant,
      label: 'Voice Personality (P15)',
      desc: 'Personalises the VYOM voice assistant to your style.',
      defaultOn: false,
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadConsents();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadConsents() async {
    final Map<AiProgramId, bool> loaded = {};
    for (final item in _consentItems) {
      loaded[item.id] = await AiConsentManager.instance.hasConsent(item.id);
    }
    if (mounted) {
      setState(() {
        _aiConsents.addAll(loaded);
        _consentsLoaded = true;
      });
    }
  }

  Future<void> _setConsent(AiProgramId id, bool value) async {
    setState(() => _aiConsents[id] = value);
    await AiConsentManager.instance.setConsent(id, value);
  }

  Widget _buildThemeSelectorSection(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Appearance & Theme',
          style: AppTextStyles.labelCaps(color: subCol),
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.instance,
          builder: (context, mode, _) {
            return Container(
              decoration: BoxDecoration(
                color: cardCol,
                borderRadius: AppDimensions.roundedDefault,
                border: Border.all(color: borderCol, width: 0.8),
                boxShadow: ThemeController.isDark(context)
                    ? null
                    : AppDimensions.softShadow,
              ),
              child: Column(
                children: [
                  _buildThemeOptionTile(
                    context: context,
                    title: 'Light Mode',
                    subtitle: 'Velvet & Rose bright editorial canvas',
                    icon: Icons.light_mode_outlined,
                    selected: mode == ThemeMode.light,
                    textCol: textCol,
                    subCol: subCol,
                    accentCol: accentCol,
                    onTap: () =>
                        ThemeController.instance.setThemeMode(ThemeMode.light),
                  ),
                  Divider(height: 0, color: borderCol.withValues(alpha: 0.5)),
                  _buildThemeOptionTile(
                    context: context,
                    title: 'Dark Mode',
                    subtitle:
                        'Deep obsidian night palette with high-contrast text',
                    icon: Icons.dark_mode_outlined,
                    selected: mode == ThemeMode.dark,
                    textCol: textCol,
                    subCol: subCol,
                    accentCol: accentCol,
                    onTap: () =>
                        ThemeController.instance.setThemeMode(ThemeMode.dark),
                  ),
                  Divider(height: 0, color: borderCol.withValues(alpha: 0.5)),
                  _buildThemeOptionTile(
                    context: context,
                    title: 'System Default',
                    subtitle: 'Matches your device appearance setting',
                    icon: Icons.brightness_auto_outlined,
                    selected: mode == ThemeMode.system,
                    textCol: textCol,
                    subCol: subCol,
                    accentCol: accentCol,
                    onTap: () =>
                        ThemeController.instance.setThemeMode(ThemeMode.system),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildThemeOptionTile({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required Color textCol,
    required Color subCol,
    required Color accentCol,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: selected ? accentCol : subCol, size: 22),
      title: Text(
        title,
        style: AppTextStyles.bodySm(color: textCol)
            .copyWith(fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
      ),
      subtitle: Text(
        subtitle,
        style: AppTextStyles.bodySm(color: subCol).copyWith(fontSize: 11),
      ),
      trailing: Icon(
        selected
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_off_rounded,
        color: selected ? accentCol : subCol,
        size: 20,
      ),
    );
  }

  Widget _buildAiPrivacySection() {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Text('AI & Privacy', style: AppTextStyles.labelCaps(color: subCol)),
        const SizedBox(height: 4),
        Text(
          'Control which VYOM Intelligence Programs are active for your account.',
          style: AppTextStyles.bodySm(color: subCol),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: cardCol,
            borderRadius: AppDimensions.roundedDefault,
            border: Border.all(color: borderCol, width: 0.8),
            boxShadow: ThemeController.isDark(context)
                ? null
                : AppDimensions.softShadow,
          ),
          child: !_consentsLoaded
              ? const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                )
              : Column(
                  children: _consentItems.map((item) {
                    final value = _aiConsents[item.id] ?? item.defaultOn;
                    return Column(
                      children: [
                        SwitchListTile(
                          value: value,
                          onChanged: (v) => _setConsent(item.id, v),
                          activeThumbColor: accentCol,
                          title: Text(
                            item.label,
                            style: AppTextStyles.bodySm(color: textCol),
                          ),
                          subtitle: Text(
                            item.desc,
                            style: AppTextStyles.bodySm(color: subCol)
                                .copyWith(fontSize: 11),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 2,
                          ),
                        ),
                        if (item != _consentItems.last)
                          Divider(
                            height: 0,
                            color: borderCol.withValues(alpha: 0.5),
                          ),
                      ],
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final userEmail = user?.email ?? 'Julian Carter (Guest Mode)';
    final isDark = ThemeController.isDark(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Settings & Membership',
          style: AppTextStyles.titleSm(color: textCol),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        children: [
          // Current Membership Tier Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.vyomColors.primarySoft,
              borderRadius: AppDimensions.roundedDefault,
              border: Border.all(color: accentCol, width: 1.2),
              boxShadow: isDark ? null : AppDimensions.softShadow,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CURRENT ACCOUNT',
                        style: AppTextStyles.labelCaps(color: accentCol),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        userEmail,
                        style: AppTextStyles.titleSm(color: textCol)
                            .copyWith(fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        BillingService.isBillingEnabled
                            ? '${BillingService.instance.entitlement.isPremium ? 'Premium' : 'Free'} • ${BillingService.instance.entitlement.status}'
                            : 'Free Tier • Subscriptions unavailable in this release',
                        style: AppTextStyles.labelSm(color: subCol),
                      ),
                    ],
                  ),
                ),
                if (BillingService.isBillingEnabled)
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pushNamed(
                        context,
                        RouteNames.subscriptionTiers,
                      );
                    },
                    child: const Text('Manage'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _buildThemeSelectorSection(context),

          Text(
            'Preferences & Controls',
            style: AppTextStyles.labelCaps(color: subCol),
          ),
          const SizedBox(height: 8),
          _buildSettingsGroup([
            _buildActionTile(
              'Notifications Hub',
              Icons.notifications_outlined,
              () => Navigator.pushNamed(context, RouteNames.notifications),
            ),
            _buildActionTile(
              'Privacy & Data Rights Center',
              Icons.privacy_tip_outlined,
              () => Navigator.pushNamed(context, RouteNames.privacyCenter),
            ),
            _buildActionTile(
              'Device Permissions',
              Icons.security_outlined,
              _openDevicePermissions,
            ),
            _buildActionTile(
              'Travel Mode & Passport',
              Icons.flight_takeoff,
              () => Navigator.pushNamed(context, RouteNames.travelMode),
            ),
            _buildActionTile(
              'VYOM Ecosystem & Experiences Hub',
              Icons.auto_awesome,
              () => Navigator.pushNamed(context, RouteNames.experiencesHub),
            ),
          ]),
          _buildAiPrivacySection(),
          const SizedBox(height: 20),

          Text(
            'Trust & Safety',
            style: AppTextStyles.labelCaps(
              color: ThemeController.subtextColor(context),
            ),
          ),
          const SizedBox(height: 8),
          _buildSettingsGroup([
            _buildActionTile(
              'VYOM Trust & Safety Center',
              Icons.verified_user_outlined,
              () => Navigator.pushNamed(context, RouteNames.trustCenter),
            ),
            _buildActionTile(
              'Trusted Contacts Network',
              Icons.contact_phone_outlined,
              () => Navigator.pushNamed(context, RouteNames.trustedContacts),
            ),
            _buildActionTile(
              'Help Center & Concierge',
              Icons.help_outline,
              () => Navigator.pushNamed(context, RouteNames.helpCenter),
            ),
            _buildActionTile('Privacy Policy', Icons.policy_outlined, () async {
              final uri = Uri.parse(
                'https://www.vyomsocial.com/privacy-policy.html',
              );
              final launched = await launchUrl(
                uri,
                mode: LaunchMode.externalApplication,
              );
              if (!launched && context.mounted) {
                Navigator.pushNamed(context, RouteNames.codex);
              }
            }),
            _buildActionTile(
              'VYOM Codex & Legal Knowledge Base',
              Icons.menu_book_outlined,
              () => Navigator.pushNamed(context, RouteNames.codex),
            ),
          ]),
          const SizedBox(height: 24),

          // Logout
          Center(
            child: TextButton.icon(
              icon: const Icon(Icons.logout, color: AppColors.error),
              label: Text(
                'Log Out from VYOM',
                style: AppTextStyles.bodySm(color: AppColors.error)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
              onPressed: () async {
                await AuthService.instance.signOut();
                if (context.mounted) {
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    RouteNames.welcome,
                    (route) => false,
                  );
                }
              },
            ),
          ),
          const SizedBox(height: 8),

          // Download My Data (opens Privacy & Data Rights / Export)
          Center(
            child: TextButton.icon(
              onPressed: () =>
                  Navigator.pushNamed(context, RouteNames.privacyCenter),
              icon: const Icon(Icons.download_for_offline_outlined, size: 18),
              label: const Text('Download My Data'),
            ),
          ),

          // Delete Account
          Center(
            child: TextButton(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete VYOM Account?'),
                    content: const Text(
                      'This action is irreversible. All your profile data, match history, and date vault memories will be permanently deleted from Supabase.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.error,
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          if (!context.mounted) return;
                          final scaffold = ScaffoldMessenger.of(context);
                          scaffold.showSnackBar(
                            const SnackBar(
                              content: Text('Deleting your account...'),
                            ),
                          );
                          final success = await DatabaseService.instance
                              .deleteCurrentUserAccount();
                          if (context.mounted) {
                            scaffold.clearSnackBars();
                            if (success) {
                              scaffold.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Account permanently deleted. Goodbye 💔',
                                  ),
                                ),
                              );
                              Navigator.pushNamedAndRemoveUntil(
                                context,
                                RouteNames.welcome,
                                (route) => false,
                              );
                            } else {
                              scaffold.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Account deletion failed. Your account is still active; please try again or contact support.',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        child: const Text('Delete Account'),
                      ),
                    ],
                  ),
                );
              },
              child: Text(
                'Delete Account',
                style: AppTextStyles.caption(color: AppColors.outline)
                    .copyWith(decoration: TextDecoration.underline),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Column(
              children: [
                Text(
                  'VYOM v1.0.2 • Build 2026.12',
                  style: AppTextStyles.labelSm(color: subCol),
                ),
                const SizedBox(height: 4),
                Text(
                  'Crafted in India ❤️',
                  style: AppTextStyles.labelSm(color: subCol),
                ),
                const SizedBox(height: 6),
                Text(
                  'Powered by Vertex Originals',
                  textAlign: TextAlign.center,
                  style:
                      AppTextStyles.labelSm(
                        color: context.vyomColors.textTertiary,
                      ).copyWith(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w400,
                        letterSpacing: 0.2,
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

  Widget _buildSettingsGroup(List<Widget> children) {
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    return Container(
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: AppDimensions.roundedDefault,
        border: Border.all(color: borderCol, width: 0.8),
        boxShadow: ThemeController.isDark(context)
            ? null
            : AppDimensions.softShadow,
      ),
      child: Column(children: children),
    );
  }

  Widget _buildActionTile(String title, IconData icon, VoidCallback onTap) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);
    return ListTile(
      leading: Icon(icon, size: 20, color: accentCol),
      title: Text(title, style: AppTextStyles.bodySm(color: textCol)),
      trailing: Icon(Icons.chevron_right, size: 18, color: subCol),
      onTap: onTap,
    );
  }
}
