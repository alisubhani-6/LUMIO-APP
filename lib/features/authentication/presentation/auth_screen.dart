import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/models/user_profile.dart';
import '../data/auth_repository.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isSignUp = false;
  bool _isLoading = false;
  int _verificationStep = 0;

  AppUserRole _selectedSignUpRole = AppUserRole.student;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _gradeCtrl = TextEditingController(text: 'Grade 10');
  final _curriculumCtrl = TextEditingController(text: 'IGCSE');
  final _emailOtpCtrl = TextEditingController();
  final _phoneOtpCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _gradeCtrl.dispose();
    _curriculumCtrl.dispose();
    _emailOtpCtrl.dispose();
    _phoneOtpCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final repo = ref.read(authRepositoryProvider);
      if (_isSignUp) {
        if (_verificationStep == 0) {
          await repo.signUpPublicUser(
            role: _selectedSignUpRole,
            fullName: _nameCtrl.text,
            email: _emailCtrl.text,
            phone: _phoneCtrl.text,
            password: _passwordCtrl.text,
            grade: _selectedSignUpRole == AppUserRole.student
                ? _gradeCtrl.text
                : null,
            curriculum: _selectedSignUpRole == AppUserRole.student
                ? _curriculumCtrl.text
                : null,
          );
          if (mounted) {
            setState(() => _verificationStep = 1);
            _showMessage(
              'Enter the test PIN ${AuthRepository.testVerificationPin}.',
            );
          }
          return;
        }

        if (_verificationStep == 1) {
          await repo.verifyPublicEmailPin(
            email: _emailCtrl.text,
            token: _emailOtpCtrl.text,
          );
          if (!mounted) return;
          setState(() {
            _verificationStep = 2;
            _emailOtpCtrl.clear();
          });
          _showMessage('Enter the test PIN for mobile verification.');
          return;
        }

        await repo.verifyPublicPhonePin(
          phone: _phoneCtrl.text,
          token: _phoneOtpCtrl.text,
        );
        ref.invalidate(currentUserProfileProvider);
        if (mounted) setState(() => _verificationStep = 0);
      } else {
        final profile = await repo.signIn(
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
        );
        if (profile.role == AppUserRole.parent ||
            profile.role == AppUserRole.student) {
          _phoneCtrl.text = profile.phone ?? '';
          if (!profile.emailVerified) {
            if (mounted) {
              setState(() {
                _isSignUp = true;
                _verificationStep = 1;
              });
              _showMessage(
                'Enter the test PIN ${AuthRepository.testVerificationPin}.',
              );
            }
            return;
          }

          if (!profile.phoneVerified) {
            if (mounted) {
              setState(() {
                _isSignUp = true;
                _verificationStep = 2;
              });
              _showMessage('Enter the test PIN for mobile verification.');
            }
          }
        }
      }
    } catch (e) {
      if (mounted) {
        _showMessage(e.toString().replaceFirst('Exception: ', ''), error: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: error ? AppColors.error : null,
        content: Text(message),
      ),
    );
  }

  Future<void> _sendPasswordReset() async {
    final email = _emailCtrl.text.trim();
    if (!email.contains('@')) {
      _showMessage('Enter your email address first.', error: true);
      return;
    }

    setState(() => _isLoading = true);
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(email);
      if (mounted) {
        _showMessage('If the account exists, a password reset email was sent.');
      }
    } catch (e) {
      if (mounted) _showMessage(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showWelcomePanel = constraints.maxWidth >= 1000;
            return Row(
              children: [
                if (showWelcomePanel)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(48),
                      child: _buildWelcomePanel(context, isDark),
                    ),
                  ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: AppColors.lavender,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: AppColors.charcoal,
                                            width: 1.2,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.auto_awesome,
                                          color: AppColors.charcoal,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        'Lumio',
                                        style: AppTypography.brandDisplay(
                                          fontSize: 30,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _verificationStep == 1
                                        ? 'Verify your email address'
                                        : _verificationStep == 2
                                        ? 'Verify your mobile number'
                                        : _isSignUp
                                        ? 'Create a Student or Parent account'
                                        : 'Sign in to your Lumio workspace',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 20),

                                  if (_verificationStep == 0) ...[
                                    SegmentedButton<bool>(
                                      segments: const [
                                        ButtonSegment(
                                          value: false,
                                          label: Text('Sign In'),
                                        ),
                                        ButtonSegment(
                                          value: true,
                                          label: Text('Sign Up'),
                                        ),
                                      ],
                                      selected: {_isSignUp},
                                      onSelectionChanged: (val) {
                                        setState(() {
                                          _isSignUp = val.first;
                                          _verificationStep = 0;
                                        });
                                      },
                                    ),
                                    const SizedBox(height: 20),
                                  ],

                                  if (_isSignUp && _verificationStep == 0) ...[
                                    Text(
                                      'Account Type',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelLarge,
                                    ),
                                    const SizedBox(height: 8),
                                    SegmentedButton<AppUserRole>(
                                      segments: const [
                                        ButtonSegment(
                                          value: AppUserRole.student,
                                          icon: Icon(Icons.school_outlined),
                                          label: Text('Student'),
                                        ),
                                        ButtonSegment(
                                          value: AppUserRole.parent,
                                          icon: Icon(
                                            Icons.family_restroom_outlined,
                                          ),
                                          label: Text('Parent'),
                                        ),
                                      ],
                                      selected: {_selectedSignUpRole},
                                      onSelectionChanged: (val) => setState(
                                        () => _selectedSignUpRole = val.first,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    TextFormField(
                                      controller: _nameCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Full Name',
                                      ),
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty)
                                          ? 'Required'
                                          : null,
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _phoneCtrl,
                                      keyboardType: TextInputType.phone,
                                      decoration: const InputDecoration(
                                        labelText: 'Mobile Number',
                                        hintText: '+14155552671',
                                      ),
                                      validator: (v) {
                                        final phone = v?.replaceAll(
                                          RegExp(r'[\s()-]'),
                                          '',
                                        );
                                        if (phone == null ||
                                            !RegExp(
                                              r'^\+[1-9]\d{7,14}$',
                                            ).hasMatch(phone)) {
                                          return 'Use international format, e.g. +14155552671';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    if (_selectedSignUpRole ==
                                        AppUserRole.student) ...[
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextFormField(
                                              controller: _gradeCtrl,
                                              decoration: const InputDecoration(
                                                labelText: 'Grade',
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: TextFormField(
                                              controller: _curriculumCtrl,
                                              decoration: const InputDecoration(
                                                labelText: 'Curriculum',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                  ],

                                  if (_verificationStep == 0) ...[
                                    TextFormField(
                                      controller: _emailCtrl,
                                      keyboardType: TextInputType.emailAddress,
                                      decoration: const InputDecoration(
                                        labelText: 'Email Address',
                                      ),
                                      validator: (v) =>
                                          (v == null || !v.contains('@'))
                                          ? 'Enter a valid email'
                                          : null,
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _passwordCtrl,
                                      obscureText: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Password',
                                      ),
                                      validator: (v) =>
                                          (v == null || v.length < 6)
                                          ? 'Minimum 6 characters'
                                          : null,
                                    ),
                                  ] else if (_verificationStep == 1) ...[
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.darkSurfaceElevated
                                            : AppColors.lavenderLight,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text(
                                        'Use the test PIN 123456. You must complete both verification steps before accessing the app.',
                                        style: TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    TextFormField(
                                      controller: _emailOtpCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Email test PIN',
                                      ),
                                      validator: (v) =>
                                          (v == null || v.trim().length != 6)
                                          ? 'Enter the 6-digit test PIN'
                                          : null,
                                    ),
                                  ] else ...[
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.darkSurfaceElevated
                                            : AppColors.lavenderLight,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text(
                                        'Use the test PIN 123456 for mobile verification. No SMS will be sent.',
                                        style: TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    TextFormField(
                                      controller: _phoneOtpCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Mobile test PIN',
                                      ),
                                      validator: (v) =>
                                          (v == null || v.trim().length != 6)
                                          ? 'Enter the 6-digit test PIN'
                                          : null,
                                    ),
                                  ],

                                  const SizedBox(height: 22),
                                  ElevatedButton(
                                    onPressed: _isLoading ? null : _submit,
                                    child: _isLoading
                                        ? const SizedBox(
                                            height: 20,
                                            width: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.charcoal,
                                            ),
                                          )
                                        : Text(
                                            _verificationStep == 1
                                                ? 'Verify Email'
                                                : _verificationStep == 2
                                                ? 'Verify Mobile & Activate'
                                                : _isSignUp
                                                ? 'Create Account'
                                                : 'Sign In',
                                          ),
                                  ),
                                  if (!_isSignUp && _verificationStep == 0) ...[
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton(
                                        onPressed: _isLoading
                                            ? null
                                            : _sendPasswordReset,
                                        child: const Text('Forgot password?'),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      'Employees (Teachers & Administrators) sign in with company-provisioned credentials.',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelSmall,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildWelcomePanel(BuildContext context, bool isDark) {
    final foreground = isDark ? AppColors.darkTextPrimary : AppColors.charcoal;
    final background = isDark
        ? AppColors.darkSurfaceElevated
        : AppColors.lavenderLight;

    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: background),
          Positioned(
            top: -90,
            right: -80,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                color: AppColors.orange.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -120,
            left: -60,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                color: AppColors.mintGreen.withValues(alpha: 0.28),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(48),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.lavender,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: AppColors.charcoal, width: 1.2),
                  ),
                  child: const Icon(
                    Icons.auto_awesome,
                    color: AppColors.charcoal,
                    size: 23,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'Learning is brighter together.',
                  style: AppTypography.brandDisplay(
                    fontSize: 44,
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'One thoughtful space for students, families, and teachers to learn, plan, and stay connected.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: foreground.withValues(alpha: 0.78),
                  ),
                ),
                const SizedBox(height: 36),
                const _WelcomeFeature(
                  icon: Icons.school_outlined,
                  label: 'Keep learning on track',
                ),
                const SizedBox(height: 14),
                const _WelcomeFeature(
                  icon: Icons.calendar_month_outlined,
                  label: 'See classes and progress at a glance',
                ),
                const SizedBox(height: 14),
                const _WelcomeFeature(
                  icon: Icons.chat_bubble_outline,
                  label: 'Stay close to your learning community',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeFeature extends StatelessWidget {
  final IconData icon;
  final String label;

  const _WelcomeFeature({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    );
  }
}
