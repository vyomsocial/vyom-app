import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/utils/password_validator.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';
import '../widgets/vyom_text_field.dart';

class Step01AccountSetupScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;

  const Step01AccountSetupScreen({super.key, this.data, this.onNext});

  @override
  State<Step01AccountSetupScreen> createState() =>
      _Step01AccountSetupScreenState();
}

class _Step01AccountSetupScreenState extends State<Step01AccountSetupScreen> {
  final _formKey = GlobalKey<FormState>();

  final _fullNameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _usernameController = TextEditingController();
  final _instagramController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _agreeTerms = false;
  bool _agreePrivacy = false;
  bool _isLoading = false;

  String? _usernameStatus; // null, 'checking', 'available', 'taken'

  bool get _isAlreadySignedIn => AuthService.instance.isAuthenticated;

  @override
  void initState() {
    super.initState();
    final user = AuthService.instance.currentUser;
    final d = widget.data;
    final metaName =
        user?.userMetadata?['full_name']?.toString() ??
        user?.userMetadata?['name']?.toString() ??
        '';
    _fullNameController.text = (d?.fullName?.isNotEmpty == true)
        ? d!.fullName!
        : metaName;
    _displayNameController.text = (d?.displayName?.isNotEmpty == true)
        ? d!.displayName!
        : metaName;
    _emailController.text = (d?.email?.isNotEmpty == true)
        ? d!.email!
        : (user?.email ?? '');
    _phoneController.text = d?.phone ?? '';
    _usernameController.text = d?.username ?? '';
    _instagramController.text = d?.instagramId ?? '';
    if (_isAlreadySignedIn) {
      _agreeTerms = d?.consentTerms ?? true;
      _agreePrivacy = d?.consentPrivacy ?? true;
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _displayNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _usernameController.dispose();
    _instagramController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String value) {
    final trimmed = value.trim();
    if (trimmed.length < 3) {
      setState(() => _usernameStatus = null);
      return;
    }
    setState(() => _usernameStatus = 'checking');
    Future.delayed(const Duration(milliseconds: 500), () async {
      if (!mounted || _usernameController.text.trim() != trimmed) return;
      final isAvailable = await DatabaseService.instance.isUsernameAvailable(
        trimmed,
      );
      if (!mounted || _usernameController.text.trim() != trimmed) return;
      setState(() => _usernameStatus = isAvailable ? 'available' : 'taken');
    });
  }

  Widget _usernameStatusIcon() {
    switch (_usernameStatus) {
      case 'checking':
        return const Padding(
          padding: EdgeInsets.all(12),
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      case 'available':
        return const Icon(Icons.check_circle_rounded, color: AppColors.success);
      case 'taken':
        return const Icon(Icons.cancel_rounded, color: AppColors.error);
      default:
        return const SizedBox.shrink();
    }
  }

  bool get _canProceed => _agreeTerms && _agreePrivacy;

  Future<void> _onNext() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_agreeTerms || !_agreePrivacy) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please accept the Terms of Service and Privacy Policy.',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final rawInsta = _instagramController.text.trim();
      final cleanInsta = rawInsta.startsWith('@')
          ? rawInsta.substring(1)
          : rawInsta;
      widget.data?.setStepData(1, {
        'fullName': _fullNameController.text.trim(),
        'displayName': _displayNameController.text.trim().isNotEmpty
            ? _displayNameController.text.trim()
            : _fullNameController.text.trim(),
        'email': _emailController.text.trim(),
        'phone': _phoneController.text.trim(),
        'username': _usernameController.text.trim(),
        'instagramId': cleanInsta,
        'consentTerms': _agreeTerms,
        'consentPrivacy': _agreePrivacy,
      });

      if (!_isAlreadySignedIn) {
        final response = await AuthService.instance.signUpWithEmail(
          email: _emailController.text,
          password: _passwordController.text,
          fullName: _fullNameController.text,
        );
        if (response.session == null) {
          if (!mounted) return;
          await _showEmailConfirmationPendingDialog(
            _emailController.text.trim(),
          );
          return;
        }
      }
      if (mounted) {
        if (widget.onNext != null) {
          widget.onNext!();
        } else {
          Navigator.pushNamed(context, RouteNames.onboardingFlow, arguments: 2);
        }
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } on Exception catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showEmailConfirmationPendingDialog(String email) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Verify Your Email'),
        content: Text(
          'We sent a verification link to $email. Please confirm your email address, then sign in to continue onboarding.',
        ),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await Supabase.instance.client.auth.resend(
                  type: OtpType.signup,
                  email: email,
                );
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Verification email resent.')),
                );
              } catch (_) {
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Could not resend verification email right now.',
                    ),
                  ),
                );
              }
            },
            child: const Text('Resend Email'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.pushNamedAndRemoveUntil(
                context,
                RouteNames.welcome,
                (_) => false,
              );
            },
            child: const Text('Back to Sign In'),
          ),
        ],
      ),
    );
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      final response = await AuthService.instance.signInWithGoogle();
      if (response == null || response.user == null) {
        // User canceled the Google Sign-In account selection
        return;
      }
      if (!mounted) return;
      if (mounted) {
        if (widget.onNext != null) {
          widget.onNext!();
        } else {
          Navigator.pushNamed(context, RouteNames.onboardingFlow, arguments: 2);
        }
      }
    } on Exception catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      stepNumber: 1,
      title: 'Create Your Account',
      subtitle: 'Let\'s start with the basics.',
      isLoading: _isLoading,
      canProceed: _canProceed,
      onNext: _onNext,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VyomTextField(
              controller: _fullNameController,
              label: 'Full Name *',
              hint: 'Your legal full name',
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Full name is required'
                  : null,
            ),
            const SizedBox(height: AppDimensions.spaceMd),
            VyomTextField(
              controller: _displayNameController,
              label: 'Display Name *',
              hint: 'How you appear on VYOM',
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Display name is required'
                  : null,
            ),
            const SizedBox(height: AppDimensions.spaceMd),
            VyomTextField(
              controller: _emailController,
              label: 'Email *',
              hint: 'you@example.com',
              keyboardType: TextInputType.emailAddress,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Email is required';
                final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');
                if (!emailRegex.hasMatch(v.trim())) {
                  return 'Enter a valid email';
                }
                return null;
              },
            ),
            const SizedBox(height: AppDimensions.spaceMd),
            VyomTextField(
              controller: _phoneController,
              label: 'Phone (Optional)',
              hint: '+91 98765 43210',
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: AppDimensions.spaceMd),
            VyomTextField(
              controller: _usernameController,
              label: 'Username *',
              hint: 'unique_username',
              suffixIcon: _usernameStatusIcon(),
              onChanged: _onUsernameChanged,
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Username is required';
                }
                if (v.length < 3 || v.length > 20) {
                  return 'Username must be 3–20 characters';
                }
                if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(v)) {
                  return 'Only letters, numbers, and underscores';
                }
                if (_usernameStatus == 'taken') return 'Username is taken';
                return null;
              },
            ),
            if (_usernameStatus == 'available')
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 4),
                child: Text(
                  '✓ Available',
                  style: AppTextStyles.bodySm(color: AppColors.success),
                ),
              )
            else if (_usernameStatus == 'taken')
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 4),
                child: Text(
                  '✗ Taken',
                  style: AppTextStyles.bodySm(color: AppColors.error),
                ),
              )
            else if (_usernameStatus == 'checking')
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 4),
                child: Text(
                  'Checking availability...',
                  style: AppTextStyles.bodySm(),
                ),
              ),
            const SizedBox(height: AppDimensions.spaceMd),
            VyomTextField(
              controller: _instagramController,
              label: 'Instagram ID *',
              hint: '@your_insta_handle',
              prefixIcon: const Icon(
                Icons.alternate_email_rounded,
                color: AppColors.primary,
                size: 20,
              ),
              validator: (v) {
                final raw = (v ?? '').trim();
                final handle = raw.startsWith('@') ? raw.substring(1) : raw;
                if (handle.isEmpty) return 'Instagram ID is required';
                if (handle.length > 30) {
                  return 'Instagram ID must be under 30 characters';
                }
                if (!RegExp(r'^[a-zA-Z0-9._]+$').hasMatch(handle)) {
                  return 'Only letters, numbers, dots, and underscores';
                }
                return null;
              },
            ),
            if (!_isAlreadySignedIn) ...[
              const SizedBox(height: AppDimensions.spaceMd),
              VyomTextField(
                controller: _passwordController,
                label: 'Password *',
                obscureText: _obscurePassword,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: AppColors.onSurfaceVariant,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
                validator: PasswordValidator.validateForSignUp,
              ),
              const SizedBox(height: AppDimensions.spaceMd),
              VyomTextField(
                controller: _confirmPasswordController,
                label: 'Confirm Password *',
                obscureText: _obscureConfirm,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureConfirm
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: AppColors.onSurfaceVariant,
                  ),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) {
                    return 'Please confirm your password';
                  }
                  if (v != _passwordController.text) {
                    return 'Passwords do not match';
                  }
                  return null;
                },
              ),
            ],
            const SizedBox(height: AppDimensions.spaceLg),

            // Consent checkboxes
            _ConsentRow(
              value: _agreeTerms,
              onChanged: (v) => setState(() => _agreeTerms = v ?? false),
              label: 'I agree to the ',
              linkLabel: 'Terms of Service',
              onLinkTap: () => Navigator.pushNamed(context, RouteNames.codex),
            ),
            const SizedBox(height: AppDimensions.spaceSm),
            _ConsentRow(
              value: _agreePrivacy,
              onChanged: (v) => setState(() => _agreePrivacy = v ?? false),
              label: 'I agree to the ',
              linkLabel: 'Privacy Policy',
              onLinkTap: () => Navigator.pushNamed(context, RouteNames.codex),
            ),

            const SizedBox(height: AppDimensions.spaceLg),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.spaceMd,
                  ),
                  child: Text('or', style: AppTextStyles.bodyMd()),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: AppDimensions.spaceMd),

            OutlinedButton.icon(
              onPressed: _signInWithGoogle,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.outlineVariant),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    AppDimensions.radiusDefault,
                  ),
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: const Icon(Icons.g_mobiledata_rounded, size: 24),
              label: Text(
                'Continue with Google',
                style: AppTextStyles.labelInteractive(),
              ),
            ),
            const SizedBox(height: AppDimensions.spaceMd),

            Center(
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Already have an account? Sign in',
                  style: AppTextStyles.bodyMd(color: AppColors.primary),
                ),
              ),
            ),
            const SizedBox(height: AppDimensions.spaceLg),
          ],
        ),
      ),
    );
  }
}

class _ConsentRow extends StatelessWidget {
  final bool value;
  final ValueChanged<bool?> onChanged;
  final String label;
  final String linkLabel;
  final VoidCallback onLinkTap;

  const _ConsentRow({
    required this.value,
    required this.onChanged,
    required this.label,
    required this.linkLabel,
    required this.onLinkTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Checkbox(
          value: value,
          onChanged: onChanged,
          activeColor: AppColors.primary,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        Expanded(
          child: GestureDetector(
            onTap: () => onChanged(!value),
            child: RichText(
              text: TextSpan(
                style: AppTextStyles.bodyMd(color: AppColors.onSurface),
                children: [
                  TextSpan(text: label),
                  WidgetSpan(
                    child: GestureDetector(
                      onTap: onLinkTap,
                      child: Text(
                        linkLabel,
                        style: AppTextStyles.bodyMd(color: AppColors.primary)
                            .copyWith(decoration: TextDecoration.underline),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
