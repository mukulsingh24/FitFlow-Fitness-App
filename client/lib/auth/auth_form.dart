import '../v2/ui.dart';
import 'package:flutter/material.dart';
import './register.dart';
import './forgot.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../main/main_navigation.dart';

class AuthForm extends StatefulWidget {
  final bool register;
  const AuthForm({super.key, this.register = false});

  @override
  State<AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<AuthForm> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController();
  bool hidden = true, confirmHidden = true, busy = false;
  bool get register => widget.register;

  @override
  void dispose() {
    for (final c in [name, email, password, confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> signInWithGoogle() async {
    await GoogleSignIn.instance.initialize(
      serverClientId:
          '843672616688-p9ens6jme89p0di38e8p59ommjjru0nr.apps.googleusercontent.com',
    );

    final GoogleSignInAccount googleUser = await GoogleSignIn.instance
        .authenticate();

    final GoogleSignInAuthentication googleAuth = googleUser.authentication;

    final OAuthCredential credential = GoogleAuthProvider.credential(
      idToken: googleAuth.idToken,
    );

    await FirebaseAuth.instance.signInWithCredential(credential);
  }

  Future<void> submit({bool google = false}) async {
    if (busy || (!google && !form.currentState!.validate())) return;
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    try {
      if (google) {
        await signInWithGoogle();
      } else if (register) {
        final result = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
              email: email.text.trim(),
              password: password.text,
            );
        await result.user?.updateDisplayName(name.text.trim());
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
        (_) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      toast(context, switch (e.code) {
        'email-already-in-use' => 'An account already exists with this email.',
        'invalid-email' => 'Enter a valid email address.',
        'weak-password' => 'Choose a stronger password.',
        'user-disabled' => 'This account has been disabled.',
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'Invalid email or password.',
        'too-many-requests' => 'Too many attempts. Please try again later.',
        _ => 'Could not finish. Check your connection and try again.',
      });
    } on GoogleSignInException catch (e) {
      if (mounted && e.code != GoogleSignInExceptionCode.canceled) {
        toast(context, 'Google sign-in failed. Please try again.');
      }
    } catch (_) {
      if (mounted) toast(context, 'Could not finish. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  InputDecoration field(String title, IconData icon, {Widget? suffix}) =>
      InputDecoration(
        labelText: title,
        labelStyle: type(14, muted, FontWeight.w500),
        prefixIcon: Icon(icon, size: 20, color: muted),
        suffixIcon: suffix,
        fillColor: Colors.white,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: green, width: 1.5),
        ),
        errorMaxLines: 2,
      );

  Widget secret({bool repeat = false}) {
    final obscure = repeat ? confirmHidden : hidden;
    final last = !register || repeat;
    return TextFormField(
      controller: repeat ? confirm : password,
      obscureText: obscure,
      autofillHints: [
        register ? AutofillHints.newPassword : AutofillHints.password,
      ],
      textInputAction: last ? TextInputAction.done : TextInputAction.next,
      onFieldSubmitted: last ? (_) => submit() : null,
      decoration: field(
        repeat ? 'Confirm password' : 'Password',
        Icons.lock_outline_rounded,
        suffix: IconButton(
          tooltip: obscure ? 'Show password' : 'Hide password',
          icon: Icon(
            obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            size: 20,
            color: muted,
          ),
          onPressed: () => setState(() {
            if (repeat) {
              confirmHidden = !confirmHidden;
            } else {
              hidden = !hidden;
            }
          }),
        ),
      ),
      validator: (v) {
        if (v == null || v.isEmpty) {
          return repeat
              ? 'Please confirm your password'
              : 'Password is required';
        }
        if (repeat && v != password.text) return 'Passwords do not match';
        return v.length < 6 ? 'Use at least 6 characters' : null;
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
            child: AutofillGroup(
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        brand(),
                        const Spacer(),
                        TextButton(
                          onPressed: busy
                              ? null
                              : () {
                                  if (register) {
                                    Navigator.maybePop(context);
                                  } else {
                                    open(context, const RegisterScreen());
                                  }
                                },
                          child: Text(
                            register ? 'Sign in' : 'Sign up',
                            style: type(15, green),
                          ),
                        ),
                      ],
                    ),
                    gap(14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: AspectRatio(
                        aspectRatio: 2.4,
                        child: Image.asset(
                          'assets/train.png',
                          fit: BoxFit.cover,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                    gap(22),
                    Text(
                      register ? 'Create your account' : 'Welcome back',
                      style: type(29, ink, FontWeight.w800),
                    ),
                    gap(18),
                    if (register) ...[
                      TextFormField(
                        controller: name,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.name],
                        textInputAction: TextInputAction.next,
                        decoration: field(
                          'Your name',
                          Icons.person_outline_rounded,
                        ),
                        validator: (v) => (v?.trim().length ?? 0) < 3
                            ? 'Enter at least 3 characters'
                            : null,
                      ),
                      gap(12),
                    ],
                    TextFormField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      decoration: field(
                        'Email address',
                        Icons.alternate_email_rounded,
                      ),
                      validator: (v) =>
                          RegExp(
                            r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                          ).hasMatch(v?.trim() ?? '')
                          ? null
                          : 'Enter a valid email address',
                    ),
                    gap(12),
                    secret(),
                    if (register) ...[
                      gap(12),
                      secret(repeat: true),
                      gap(18),
                    ] else
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: busy
                              ? null
                              : () =>
                                    open(context, const ForgotPasswordScreen()),
                          child: const Text('Forgot password?'),
                        ),
                      ),
                    FilledButton(
                      onPressed: busy ? null : submit,
                      child: busy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(register ? 'Create account' : 'Sign in'),
                                gap(10),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  color: lime,
                                  size: 20,
                                ),
                              ],
                            ),
                    ),
                    gap(16),
                    Row(
                      children: [
                        const Expanded(child: Divider(color: line)),
                        gap(),
                        note('or'),
                        gap(),
                        const Expanded(child: Divider(color: line)),
                      ],
                    ),
                    gap(16),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: line),
                      ),
                      onPressed: busy ? null : () => submit(google: true),
                      icon: Text(
                        'G',
                        style: type(20, Colors.blue, FontWeight.w800),
                      ),
                      label: Text('Continue with Google', style: type(14)),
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
