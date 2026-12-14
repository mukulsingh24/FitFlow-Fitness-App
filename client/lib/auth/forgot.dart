import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../v2/ui.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();

  bool isSending = false;
  bool isSent = false;

  @override
  void dispose() {
    emailController.dispose();
    super.dispose();
  }

  Future<void> resetPassword() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      isSending = true;
    });

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: emailController.text.trim(),
      );
      if (mounted) setState(() => isSent = true);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'user-not-found') {
        setState(() => isSent = true);
      } else {
        toast(
          context,
          e.code == 'too-many-requests'
              ? 'Too many requests. Please try again later.'
              : 'Could not request a reset. Check your email and connection.',
        );
      }
    } catch (_) {
      if (mounted) {
        toast(context, 'Could not request a reset. Please try again.');
      }
    } finally {
      if (mounted) setState(() => isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: brand()),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: orb(
                      isSent
                          ? Icons.mark_email_read_outlined
                          : Icons.lock_reset_rounded,
                      color: lime,
                      size: 60,
                    ),
                  ),
                  gap(22),
                  Text(
                    isSent ? 'Check your email' : 'Reset your password',
                    style: type(29, ink, FontWeight.w800),
                  ),
                  gap(10),
                  note(
                    isSent
                        ? 'If this address has a FitFlow account, look for a reset link in your inbox or spam folder.'
                        : 'Enter your account email to request a password reset link.',
                  ),
                  gap(22),
                  TextFormField(
                    controller: emailController,
                    autofillHints: const [AutofillHints.email],
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    enabled: !isSending,
                    onChanged: (_) {
                      if (isSent) setState(() => isSent = false);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Email address',
                      prefixIcon: Icon(Icons.alternate_email_rounded),
                      fillColor: Colors.white,
                    ),
                    validator: (v) =>
                        RegExp(
                          r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                        ).hasMatch(v?.trim() ?? '')
                        ? null
                        : 'Enter a valid email address',
                  ),
                  gap(18),
                  actionButton(
                    isSending
                        ? 'Requesting…'
                        : isSent
                        ? 'Resend link'
                        : 'Send reset link',
                    Icons.mail_outline_rounded,
                    isSending ? null : resetPassword,
                  ),
                  gap(8),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Back to sign in'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
