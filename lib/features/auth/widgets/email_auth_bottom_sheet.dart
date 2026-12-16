import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/password_validator.dart';
import '../../../core/utils/adult_eligibility.dart';

class EmailAuthBottomSheet extends StatefulWidget {
  const EmailAuthBottomSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const EmailAuthBottomSheet(),
    );
  }

  @override
  State<EmailAuthBottomSheet> createState() => _EmailAuthBottomSheetState();
}

class _EmailAuthBottomSheetState extends State<EmailAuthBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();

  bool _isSignUp = false;
  bool _isLoading = false;
  bool _obscurePassword = true;
  DateTime? _selectedDob;
  String? _errorMessage;
  String? _successMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickSignUpDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _selectedDob ?? AdultEligibility.latestAdultBirthDate(asOf: now),
      firstDate: DateTime(now.year - 120, 1, 1),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: 'SELECT YOUR DATE OF BIRTH (18+)',
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDob = picked;
        _errorMessage = AdultEligibility.isAdult(picked, asOf: now)
            ? null
            : 'VYOM is strictly 18+. You must be at least 18 years old to register.';
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_isSignUp) {
      if (_selectedDob == null) {
        setState(() {
          _errorMessage =
              'Please select your date of birth. VYOM is strictly 18+.';
        });
        return;
      }
      if (!AdultEligibility.isAdult(_selectedDob)) {
        setState(() {
          _errorMessage =
              'VYOM is strictly 18+. Users under 18 cannot create an account.';
        });
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      if (_isSignUp) {
        final response = await AuthService.instance.signUpWithEmail(
          email: _emailController.text,
          password: _passwordController.text,
          fullName: _nameController.text,
        );

        if (!mounted) return;

        if (response.user != null) {
          if (response.session != null && _selectedDob != null) {
            final dobDate =
                '${_selectedDob!.year.toString().padLeft(4, '0')}-${_selectedDob!.month.toString().padLeft(2, '0')}-${_selectedDob!.day.toString().padLeft(2, '0')}';
            try {
              await Supabase.instance.client.rpc(
                'verify_my_adult_dob_v1',
                params: {'p_dob': dobDate},
              );
            } catch (_) {
              // Fallback for environments where verify_my_adult_dob_v1 is pending deployment.
              try {
                await Supabase.instance.client.from('user_profiles').upsert({
                  'user_id': response.user!.id,
                  'date_of_birth_private': DateTime.utc(
                    _selectedDob!.year,
                    _selectedDob!.month,
                    _selectedDob!.day,
                  ).toIso8601String(),
                }, onConflict: 'user_id');
              } catch (_) {}
            }
          }
          if (!mounted) return;
          if (response.session == null) {
            setState(() {
              _successMessage = 'Account created. Verify your email, then sign in to continue.';
            });
            return;
          }
          final messenger = ScaffoldMessenger.of(context);
          Navigator.pop(context);
          messenger.showSnackBar(
            SnackBar(
              backgroundColor: AppColors.primary,
              content: Text(
                'Welcome to VYOM, ${_nameController.text.isNotEmpty ? _nameController.text : "Explorer"}! Please complete your profile details.',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          );
          Navigator.pushReplacementNamed(context, RouteNames.onboardingFlow);
        }
      } else {
        final response = await AuthService.instance.signInWithEmail(
          email: _emailController.text,
          password: _passwordController.text,
        );

        if (!mounted) return;

        if (response.user != null) {
          await ProfileService.instance.initialize();
          final isEligible = AdultEligibility.isEligibleMember(
            ProfileService
                .instance
                .cachedProfile
                ?.userProfile
                ?.dateOfBirthPrivate,
          );
          final isReadyForApp =
              isEligible && await DatabaseService.instance.isProfileComplete();
          if (!mounted) return;
          if (isReadyForApp) {
            await LocationService.instance.captureAfterAuthentication(context);
          }
          if (!mounted) return;
          final navigator = Navigator.of(context);
          final messenger = ScaffoldMessenger.of(context);
          navigator.pop();
          messenger.showSnackBar(
            const SnackBar(
              backgroundColor: AppColors.primary,
              content: Text(
                'Successfully authenticated with VYOM.',
                style: TextStyle(color: Colors.white),
              ),
            ),
          );
          navigator.pushReplacementNamed(
            isReadyForApp ? RouteNames.mainShell : RouteNames.onboardingFlow,
          );
        }
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _friendlyAuthError(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Unable to complete authentication right now. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleForgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please enter your email address to receive a reset link.',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await AuthService.instance.sendPasswordReset(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primary,
          content: Text('Password reset instructions sent to $email.'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text(
            'Could not send password reset email right now. Please try again later.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _friendlyAuthError(AuthException e) {
    final msg = e.message.toLowerCase();
    if (msg.contains('invalid login credentials') ||
        msg.contains('invalid_credentials') ||
        msg.contains('email not confirmed') ||
        msg.contains('user already registered')) {
      return _isSignUp
          ? 'Unable to create account with these details. Try signing in or resetting your password.'
          : 'Invalid email or password, or your email is not yet verified.';
    }
    if (msg.contains('rate limit') || msg.contains('too many requests')) {
      return 'Too many attempts. Please wait a moment before trying again.';
    }
    if (msg.contains('weak password') || msg.contains('password should be')) {
      return 'Please choose a stronger password (at least 6 characters).';
    }
    return 'Authentication could not be completed. Please check your details and try again.';
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: bottomInset + 24,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: AppDimensions.cardShadow,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Title Header
              Text(
                _isSignUp ? 'Create Your Account' : 'Welcome Back',
                textAlign: TextAlign.center,
                style: AppTextStyles.headlineMd(color: AppColors.onSurface),
              ),
              const SizedBox(height: 4),
              Text(
                _isSignUp
                    ? 'Begin your curated romantic journey with VYOM'
                    : 'Sign in to access your neural compatibility deck',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 20),

              // Mode Switcher (Sign In vs Sign Up)
              Container(
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: AppDimensions.roundedFull,
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          if (_isSignUp) {
                            setState(() {
                              _isSignUp = false;
                              _errorMessage = null;
                              _successMessage = null;
                            });
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(
                            color: !_isSignUp
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: AppDimensions.roundedFull,
                            boxShadow: !_isSignUp
                                ? AppDimensions.softShadow
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Sign In',
                            style: AppTextStyles.bodySm(
                              color: !_isSignUp
                                  ? AppColors.primary
                                  : AppColors.onSurfaceVariant,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          if (!_isSignUp) {
                            setState(() {
                              _isSignUp = true;
                              _errorMessage = null;
                              _successMessage = null;
                            });
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(
                            color: _isSignUp
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: AppDimensions.roundedFull,
                            boxShadow: _isSignUp
                                ? AppDimensions.softShadow
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Create Account',
                            style: AppTextStyles.bodySm(
                              color: _isSignUp
                                  ? AppColors.primary
                                  : AppColors.onSurfaceVariant,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Error banner if any
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.errorContainer.withValues(alpha: 0.7),
                    borderRadius: AppDimensions.roundedDefault,
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: AppColors.error,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: AppTextStyles.bodySm(color: AppColors.error)
                              .copyWith(fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (_successMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.1),
                    borderRadius: AppDimensions.roundedDefault,
                    border: Border.all(
                      color: AppColors.success.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    _successMessage!,
                    style: AppTextStyles.bodySm(color: AppColors.success)
                        .copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Full Name (only on Sign Up)
              if (_isSignUp) ...[
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Full Name',
                    hintText: 'Enter your name',
                    prefixIcon: const Icon(Icons.person_outline, size: 20),
                    filled: true,
                    fillColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerLow,
                    border: OutlineInputBorder(
                      borderRadius: AppDimensions.roundedDefault,
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppDimensions.roundedDefault,
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: AppDimensions.roundedDefault,
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  validator: (v) {
                    if (_isSignUp && (v == null || v.trim().isEmpty)) {
                      return 'Please enter your name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                InkWell(
                  key: const ValueKey('signup-dob-picker'),
                  onTap: _isLoading ? null : _pickSignUpDob,
                  borderRadius: AppDimensions.roundedDefault,
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Date of Birth (18+ Required)',
                      prefixIcon: const Icon(
                        Icons.cake_outlined,
                        size: 20,
                      ),
                      filled: true,
                      fillColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerLow,
                      border: OutlineInputBorder(
                        borderRadius: AppDimensions.roundedDefault,
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                    child: Text(
                      _selectedDob == null
                          ? 'Select your date of birth'
                          : '${_selectedDob!.day.toString().padLeft(2, '0')}/${_selectedDob!.month.toString().padLeft(2, '0')}/${_selectedDob!.year}',
                      style: AppTextStyles.bodySm(
                        color: _selectedDob == null
                            ? AppColors.onSurfaceVariant
                            : AppColors.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Email Input
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'Email Address',
                  hintText: 'your.name@example.com',
                  prefixIcon: const Icon(Icons.email_outlined, size: 20),
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
                  border: OutlineInputBorder(
                    borderRadius: AppDimensions.roundedDefault,
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: AppDimensions.roundedDefault,
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: AppDimensions.roundedDefault,
                    borderSide: const BorderSide(
                      color: AppColors.primary,
                      width: 1.5,
                    ),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Please enter your email';
                  }
                  if (!v.contains('@') || !v.contains('.')) {
                    return 'Please enter a valid email address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Password Input
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Password',
                  hintText: '••••••••',
                  prefixIcon: const Icon(Icons.lock_outline, size: 20),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off
                          : Icons.visibility,
                      size: 20,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
                  border: OutlineInputBorder(
                    borderRadius: AppDimensions.roundedDefault,
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: AppDimensions.roundedDefault,
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: AppDimensions.roundedDefault,
                    borderSide: const BorderSide(
                      color: AppColors.primary,
                      width: 1.5,
                    ),
                  ),
                ),
                validator: (v) => _isSignUp
                    ? PasswordValidator.validateForSignUp(v)
                    : PasswordValidator.validateForSignIn(v),
              ),
              const SizedBox(height: 8),

              // Forgot Password link (Sign In mode only)
              if (!_isSignUp)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _isLoading ? null : _handleForgotPassword,
                    child: Text(
                      'Forgot Password?',
                      style: AppTextStyles.labelSm(color: AppColors.primary)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),

              const SizedBox(height: 12),

              // Submit Button
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppDimensions.roundedFull,
                    ),
                    elevation: 4,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : Text(
                          _isSignUp ? 'Create VYOM Account' : 'Sign In',
                          style: AppTextStyles.labelInteractive(
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
