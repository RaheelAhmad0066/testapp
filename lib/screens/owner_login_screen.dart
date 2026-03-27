import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../blocs/auth/auth_bloc.dart';
import '../core/theme/app_theme.dart';

class OwnerLoginScreen extends StatefulWidget {
  const OwnerLoginScreen({super.key});
  @override
  State<OwnerLoginScreen> createState() => _OwnerLoginScreenState();
}

class _OwnerLoginScreenState extends State<OwnerLoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _otpFormKey = GlobalKey<FormState>();
  bool _obscure = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthAuthenticated) {
            if (state.role == 'owner') {
              context.go('/owner');
            } else {
              // Not owner — kick out
              context.read<AuthBloc>().add(const AuthLogoutRequested());
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Access denied.'),
                    backgroundColor: AppColors.error),
              );
            }
          }
          if (state is AuthError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.error),
            );
          }
        },
        builder: (context, state) {
          final isWide = MediaQuery.of(context).size.width >= 768;
          final loading = state is AuthLoading;

          return Row(
            children: [
              if (isWide)
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF0D1B2A), Color(0xFF1565C0)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.3),
                                width: 2),
                          ),
                          child: const Icon(Icons.admin_panel_settings_rounded,
                              size: 50, color: Colors.white),
                        ),
                        const SizedBox(height: 28),
                        const Text('Owner Portal',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1)),
                        const SizedBox(height: 10),
                        Text(
                          'Secure access only',
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.6),
                              fontSize: 14),
                        ),
                        const SizedBox(height: 40),
                        _SecurityBadge(label: 'Two-Factor Authentication'),
                        const SizedBox(height: 12),
                        _SecurityBadge(label: 'OTP Verification Required'),
                        const SizedBox(height: 12),
                        _SecurityBadge(label: 'Encrypted Session'),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(isWide ? 48 : 28),
                      child: Builder(builder: (context) {
                        if (state is AuthOwnerOtpSent) {
                          return _OtpStep(
                            otpFormKey: _otpFormKey,
                            otpCtrl: _otpCtrl,
                            email: state.email,
                            loading: loading,
                            onVerify: () {
                              if (!_otpFormKey.currentState!.validate()) return;
                              context.read<AuthBloc>().add(
                                    AuthOwnerOtpVerified(
                                      state.email,
                                      _otpCtrl.text.trim(),
                                    ),
                                  );
                            },
                            onResend: () {
                              context.read<AuthBloc>().add(
                                    AuthOwnerLoginRequested(
                                      _emailCtrl.text,
                                      _passCtrl.text,
                                    ),
                                  );
                            },
                          );
                        }
                        return _CredentialsStep(
                              formKey: _formKey,
                              emailCtrl: _emailCtrl,
                              passCtrl: _passCtrl,
                              obscure: _obscure,
                              loading: loading,
                              onToggleObscure: () =>
                                  setState(() => _obscure = !_obscure),
                              onLogin: () {
                                if (!_formKey.currentState!.validate()) return;
                                context.read<AuthBloc>().add(
                                      AuthOwnerLoginRequested(
                                        _emailCtrl.text,
                                        _passCtrl.text,
                                      ),
                                    );
                              },
                            );
                        }),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Step 1: Credentials ───────────────────────────────────────────────────────
class _CredentialsStep extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController emailCtrl;
  final TextEditingController passCtrl;
  final bool obscure;
  final bool loading;
  final VoidCallback onToggleObscure;
  final VoidCallback onLogin;

  const _CredentialsStep({
    required this.formKey,
    required this.emailCtrl,
    required this.passCtrl,
    required this.obscure,
    required this.loading,
    required this.onToggleObscure,
    required this.onLogin,
  });

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Step indicator
          Row(
            children: [
              _StepDot(active: true, number: '1'),
              const SizedBox(width: 8),
              Container(
                  height: 2, width: 32,
                  color: AppColors.textSecondary.withValues(alpha: 0.3)),
              const SizedBox(width: 8),
              _StepDot(active: false, number: '2'),
            ],
          ),
          const SizedBox(height: 28),
          const Text('Owner Login',
              style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('Enter your credentials to continue',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          const SizedBox(height: 32),

          TextFormField(
            controller: emailCtrl,
            keyboardType: TextInputType.emailAddress,
            style: const TextStyle(color: AppColors.textPrimary),
            validator: (v) =>
                v == null || !v.contains('@') ? 'Enter valid email' : null,
            decoration: const InputDecoration(
              labelText: 'Owner Email',
              prefixIcon: Icon(Icons.email_outlined, size: 20),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: passCtrl,
            obscureText: obscure,
            style: const TextStyle(color: AppColors.textPrimary),
            validator: (v) =>
                v == null || v.length < 6 ? 'Min 6 characters' : null,
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline, size: 20),
              suffixIcon: IconButton(
                icon: Icon(
                  obscure ? Icons.visibility_off : Icons.visibility,
                  color: AppColors.textSecondary,
                  size: 20,
                ),
                onPressed: onToggleObscure,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // OTP info banner
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.2)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    color: AppColors.primary, size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'A 6-digit OTP will be sent to your email',
                    style: TextStyle(
                        color: AppColors.primary, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),

          _GradientButton(
            label: loading ? '' : 'Continue →',
            loading: loading,
            onTap: onLogin,
          ),
        ],
      ),
    );
  }
}

// ── Step 2: OTP ───────────────────────────────────────────────────────────────
class _OtpStep extends StatelessWidget {
  final GlobalKey<FormState> otpFormKey;
  final TextEditingController otpCtrl;
  final String email;
  final bool loading;
  final VoidCallback onVerify;
  final VoidCallback onResend;

  const _OtpStep({
    required this.otpFormKey,
    required this.otpCtrl,
    required this.email,
    required this.loading,
    required this.onVerify,
    required this.onResend,
  });

  @override
  Widget build(BuildContext context) {
    return Form(
      key: otpFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Step indicator
          Row(
            children: [
              _StepDot(active: false, number: '1', done: true),
              const SizedBox(width: 8),
              Container(
                  height: 2, width: 32, color: AppColors.primary),
              const SizedBox(width: 8),
              _StepDot(active: true, number: '2'),
            ],
          ),
          const SizedBox(height: 28),

          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.sms_rounded,
                color: AppColors.success, size: 30),
          ),
          const SizedBox(height: 20),
          const Text('Verify OTP',
              style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(
            'Enter the 6-digit code sent to\n$email',
            style: const TextStyle(
                color: AppColors.textSecondary, fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 32),

          TextFormField(
            controller: otpCtrl,
            keyboardType: TextInputType.number,
            maxLength: 8,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: 6),
            validator: (v) =>
                v == null || v.length < 6 ? 'Enter the OTP code' : null,
            decoration: InputDecoration(
              counterText: '',
              hintText: '- - - - - - - -',
              hintStyle: TextStyle(
                  color: AppColors.textSecondary.withValues(alpha: 0.4),
                  letterSpacing: 6,
                  fontSize: 22),
            ),
          ),
          const SizedBox(height: 28),

          _GradientButton(
            label: 'Verify & Login',
            loading: loading,
            onTap: onVerify,
          ),
          const SizedBox(height: 16),

          Center(
            child: TextButton.icon(
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Resend OTP'),
              style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary),
              onPressed: loading ? null : onResend,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Helper widgets ────────────────────────────────────────────────────────────
class _StepDot extends StatelessWidget {
  final bool active;
  final bool done;
  final String number;
  const _StepDot(
      {required this.active, required this.number, this.done = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: done
            ? AppColors.success
            : active
                ? AppColors.primary
                : AppColors.textSecondary.withValues(alpha: 0.15),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: done
            ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
            : Text(number,
                style: TextStyle(
                    color: active ? Colors.white : AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.bold)),
      ),
    );
  }
}

class _SecurityBadge extends StatelessWidget {
  final String label;
  const _SecurityBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.shield_rounded, color: Colors.white70, size: 14),
          const SizedBox(width: 8),
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback onTap;

  const _GradientButton({
    required this.label,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: loading ? null : onTap,
      child: Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          gradient: kGradient,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: loading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2),
                )
              : Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}
