import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart'; // Needed for AuthGuard

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  bool _isLoading = false;
  bool _isSignUpMode = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  Future<void> _submitAuth({required bool isSignUp}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final email = _emailController.text.trim();
    if (!RegExp(r'^[\w-.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
      setState(() => _errorMessage = 'Please enter a valid email address.');
      setState(() => _isLoading = false);
      return;
    }
    if (_passwordController.text.trim().length < 6) {
      setState(() => _errorMessage = 'Password must be at least 6 characters.');
      setState(() => _isLoading = false);
      return;
    }

    try {
      if (isSignUp) {
        if (_nameController.text.trim().isEmpty ||
            _phoneController.text.trim().isEmpty) {
          throw FirebaseAuthException(
            code: 'missing-fields',
            message: 'Name and Phone Number are required.',
          );
        }
        UserCredential userCredential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
              email: _emailController.text.trim(),
              password: _passwordController.text.trim(),
            );

        // Beta testing: Auto-approve all new users with premium access
        final status = 'approved';

        await FirebaseFirestore.instance
            .collection('users')
            .doc(userCredential.user!.uid)
            .set({
              'email': _emailController.text.trim(),
              'name': _nameController.text.trim(),
              'phone': _phoneController.text.trim(),
              'status': status,
              'hasManualPremium': true,
              'createdAt': FieldValue.serverTimestamp(),
            });
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      }

      // Security Ticket Generator
      String sessionId = List.generate(
        32,
        (_) => Random.secure().nextInt(36).toRadixString(36),
      ).join();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('active_session_id', sessionId);

      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'currentSession': sessionId,
        }, SetOptions(merge: true));
      }

      // Bug Fix: Aggressively clear the navigator stack to prevent hanging
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const AuthGuard()),
          (route) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = e.message ?? 'An error occurred.');
    } catch (e) {
      setState(() => _errorMessage = 'An unexpected error occurred.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitGuestAuth() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      UserCredential userCredential = await FirebaseAuth.instance
          .signInAnonymously();
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userCredential.user!.uid)
          .set({
            'email': 'Guest',
            'status': 'approved',
            'isGuest': true,
            'createdAt': FieldValue.serverTimestamp(),
          });

      String sessionId = List.generate(
        32,
        (_) => Random.secure().nextInt(36).toRadixString(36),
      ).join();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('active_session_id', sessionId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("You’re studying as a guest."),
            duration: Duration(seconds: 5),
          ),
        );
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const AuthGuard()),
          (route) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = e.message ?? 'Guest login failed.');
    } catch (e) {
      setState(() => _errorMessage = 'An unexpected error occurred.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _resetPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _errorMessage = 'Enter your email address first.');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      setState(() => _errorMessage = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Check your inbox for a password reset link.'),
        ),
      );
    } on FirebaseAuthException {
      if (mounted) {
        setState(
          () => _errorMessage =
              'Could not send a reset email. Check the address.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final editing = !_isLoading;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 800;
            final gutter = wide ? 36.0 : 20.0;
            final panel = ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Padding(
                  padding: EdgeInsets.all(wide ? 32 : 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!wide) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _BrandMark(colors: colors),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Anesthesia Crash Course',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 18),
                      ],
                      Text(
                        _isSignUpMode ? 'Create your account' : 'Sign in',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _isSignUpMode
                            ? 'Keep saved questions and exam history in your account.'
                            : 'Continue your exam preparation.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 22),
                      AutofillGroup(
                        child: Column(
                          children: [
                            if (_isSignUpMode) ...[
                              TextField(
                                controller: _nameController,
                                enabled: editing,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.name],
                                decoration: const InputDecoration(
                                  labelText: 'Full name',
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextField(
                                controller: _phoneController,
                                enabled: editing,
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [
                                  AutofillHints.telephoneNumber,
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Phone number',
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],
                            TextField(
                              controller: _emailController,
                              enabled: editing,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              decoration: const InputDecoration(
                                labelText: 'Email address',
                                prefixIcon: Icon(Icons.mail_outline_rounded),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _passwordController,
                              enabled: editing,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              autofillHints: [
                                _isSignUpMode
                                    ? AutofillHints.newPassword
                                    : AutofillHints.password,
                              ],
                              onSubmitted: editing
                                  ? (_) => _submitAuth(isSignUp: _isSignUpMode)
                                  : null,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                ),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePassword
                                      ? 'Show password'
                                      : 'Hide password',
                                  onPressed: editing
                                      ? () => setState(
                                          () => _obscurePassword =
                                              !_obscurePassword,
                                        )
                                      : null,
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!_isSignUpMode)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: editing ? _resetPassword : null,
                            child: const Text('Forgot password?'),
                          ),
                        )
                      else
                        const SizedBox(height: 16),
                      if (_errorMessage case final message?) ...[
                        Semantics(
                          liveRegion: true,
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.errorContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              message,
                              style: TextStyle(color: colors.onErrorContainer),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      FilledButton(
                        onPressed: editing
                            ? () => _submitAuth(isSignUp: _isSignUpMode)
                            : null,
                        child: _isLoading
                            ? const SizedBox.square(
                                dimension: 19,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                _isSignUpMode ? 'Create account' : 'Sign in',
                              ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: editing ? _submitGuestAuth : null,
                        child: const Text('Continue as guest'),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: editing
                            ? () => setState(() {
                                _isSignUpMode = !_isSignUpMode;
                                _errorMessage = null;
                              })
                            : null,
                        child: Text(
                          _isSignUpMode
                              ? 'Back to sign in'
                              : 'Create an account',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: gutter, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 48).clamp(
                    0,
                    double.infinity,
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: wide
                        ? Row(
                            children: [
                              Expanded(child: _SignInHero(theme: theme)),
                              const SizedBox(width: 28),
                              Expanded(child: Center(child: panel)),
                            ],
                          )
                        : panel,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.colors});
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        Icons.monitor_heart_outlined,
        color: colors.onPrimaryContainer,
      ),
    );
  }
}

class _SignInHero extends StatelessWidget {
  const _SignInHero({required this.theme});
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 510),
      alignment: Alignment.bottomLeft,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: const Color(0xFF102B28),
        borderRadius: BorderRadius.circular(26),
        image: const DecorationImage(
          image: AssetImage('assets/study-room.webp'),
          fit: BoxFit.cover,
          alignment: Alignment(0.46, 0),
          colorFilter: ColorFilter.mode(Color(0x7A062824), BlendMode.darken),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.monitor_heart_outlined,
            color: Colors.white.withValues(alpha: .92),
            size: 34,
          ),
          const SizedBox(height: 18),
          Text(
            'Anesthesia\nCrash Course',
            style: theme.textTheme.headlineLarge?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 12),
          Text(
            'Practice questions and mock exams for anesthesiology trainees.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: const Color(0xFFE1F3EE),
            ),
          ),
        ],
      ),
    );
  }
}
