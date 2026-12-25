import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../widgets/accessible_widgets.dart';
import '../widgets/modern_ui.dart';
import 'register_screen.dart';
import 'role_dashboard_router.dart';
import 'settings_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _totpCtrl = TextEditingController();
  final _totpFocus = FocusNode();
  bool _obscurePassword = true;
  bool _totpRequired = false;
  String? _errorBanner;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _totpCtrl.dispose();
    _totpFocus.dispose();
    super.dispose();
  }

  String _friendlyErrorMessage(Object error) {
    if (error is ApiException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('totp') || msg.contains('2fa') || msg.contains('mfa')) {
        if (msg.contains('invalid')) {
          return 'Invalid 6-digit authenticator (TOTP) code. Please check your app and try again.';
        }
        return 'Admin 2FA code required. Enter your 6-digit authenticator (TOTP) code to sign in.';
      }
      if (error.statusCode == 401 && msg.contains('invalid email or password')) {
        return 'Incorrect email or password. Please check your credentials and try again.';
      }
      if (error.statusCode == 403 && msg.contains('verify')) {
        return 'Your email is not verified yet. Please complete OTP verification before signing in.';
      }
      if (error.statusCode == 403 && msg.contains('suspended')) {
        return 'This account has been suspended by an administrator. Contact support for help.';
      }
      if (error.statusCode == 423) {
        return 'Account temporarily locked due to repeated failed attempts. Please wait and try again later.';
      }
      return error.message;
    }
    return 'Cannot reach the FoodResQ Nexus server. Please confirm the backend is running and check your network connection.';
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;
    setState(() => _errorBanner = null);

    try {
      await auth.login(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
        totpCode: _totpCtrl.text.trim(),
      );
      if (mounted) {
        setState(() => _totpRequired = false);
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => RoleDashboardRouter.screenForRole(auth.activeRole),
          ),
          (_) => false,
        );
      }
    } catch (e) {
      final lower = e.toString().toLowerCase();
      final needsTotp =
          lower.contains('totp') || lower.contains('2fa') || lower.contains('mfa');
      final friendly = _friendlyErrorMessage(e);
      if (mounted) {
        setState(() {
          _totpRequired = needsTotp;
          _errorBanner = friendly;
        });
        if (needsTotp) {
          _totpFocus.requestFocus();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendly), backgroundColor: scheme.error),
        );
      }
    }
  }

  void _showForgotPasswordDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Forgot Password'),
        content: const Text(
          'Password reset via email OTP is available once SMTP recovery is configured. Contact your administrator if locked out.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.loginTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settingsTitle,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(26),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: BrandLogoMark(size: 52)),
                      const SizedBox(height: 14),
                      Text(
                        'Sign in to FoodResQ Nexus',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Use your registered email and password to continue.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 22),
                      if (_errorBanner != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: scheme.error.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: scheme.error.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.error_outline, color: scheme.error, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorBanner!,
                                  style: TextStyle(
                                    color: scheme.error,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      TextFormField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: l10n.emailLabel,
                          prefixIcon: const Icon(Icons.email_outlined),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Email is required';
                          if (!v.contains('@')) return 'Enter a valid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: l10n.passwordLabel,
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(_obscurePassword ? Icons.visibility : Icons.visibility_off),
                            tooltip: _obscurePassword ? 'Show Password' : 'Hide Password',
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          ),
                        ),
                        validator: (v) =>
                            (v == null || v.length < 8) ? 'Password must be at least 8 characters' : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _totpCtrl,
                        focusNode: _totpFocus,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: _totpRequired
                              ? '${l10n.totpLabel} *'
                              : l10n.totpLabel,
                          helperText: _totpRequired
                              ? 'Required for accounts with Admin access.'
                              : null,
                          helperStyle: _totpRequired
                              ? TextStyle(
                                  color: scheme.error,
                                  fontWeight: FontWeight.w600,
                                )
                              : null,
                          prefixIcon: const Icon(Icons.security_outlined),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _showForgotPasswordDialog,
                          child: const Text('Forgot Password?'),
                        ),
                      ),
                      const SizedBox(height: 6),
                      AccessibleActionButton(
                        label: l10n.loginBtn,
                        icon: Icons.login,
                        isLoading: auth.isLoading,
                        onPressed: _handleLogin,
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const RegisterScreen()),
                          ),
                          child: Text(l10n.noAccount),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
