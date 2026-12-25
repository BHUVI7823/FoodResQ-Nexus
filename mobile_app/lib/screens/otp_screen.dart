import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../widgets/accessible_widgets.dart';
import '../widgets/modern_ui.dart';
import 'login_screen.dart';

class OtpScreen extends StatefulWidget {
  final String email;
  const OtpScreen({super.key, required this.email});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpCtrl = TextEditingController();

  @override
  void dispose() {
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleVerify() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context)!;
    final auth = context.read<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;

    try {
      await auth.verifyOtp(email: widget.email, otp: _otpCtrl.text.trim());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.successVerify), backgroundColor: scheme.primary),
        );
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: scheme.error),
        );
      }
    }
  }

  Future<void> _handleResend() async {
    final auth = context.read<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;
    try {
      await auth.resendOtp(email: widget.email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('A new 6-digit OTP has been sent to your email.'),
            backgroundColor: scheme.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: scheme.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.otpTitle)),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(26),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const BrandLogoMark(size: 52, icon: Icons.mark_email_read_outlined),
                      const SizedBox(height: 14),
                      const Text('Verify Your Email', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        'Enter the 6-digit code sent to ${widget.email}',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _otpCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        textAlign: TextAlign.center,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.w800),
                        decoration: InputDecoration(labelText: l10n.otpLabel, prefixIcon: const Icon(Icons.pin)),
                        validator: (v) => (v == null || v.trim().length != 6) ? 'Enter the 6-digit OTP' : null,
                      ),
                      const SizedBox(height: 18),
                      AccessibleActionButton(
                        label: l10n.verifyBtn,
                        icon: Icons.verified_user,
                        isLoading: auth.isLoading,
                        onPressed: _handleVerify,
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: auth.isLoading ? null : _handleResend,
                        icon: const Icon(Icons.refresh),
                        label: Text(l10n.resendOtpBtn),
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
