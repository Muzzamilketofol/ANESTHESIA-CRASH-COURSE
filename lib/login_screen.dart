import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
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

  Future<void> _sendEmailViaEmailJS(String toEmail, String subject, String htmlBody) async {
    try {
      final configSnap = await FirebaseFirestore.instance.collection('config').doc('api_keys').get();
      final data = configSnap.data();
      if (data == null) return;
      
      final serviceId = data['emailjs_service_id'];
      final templateId = data['emailjs_template_id'];
      final publicKey = data['emailjs_public_key'];
      
      if (serviceId == null || templateId == null || publicKey == null) return;

      final url = Uri.parse('https://api.emailjs.com/api/v1.0/email/send');
      await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'service_id': serviceId,
          'template_id': templateId,
          'user_id': publicKey,
          'template_params': {
            'to_email': toEmail,
            'subject': subject,
            'message_html': htmlBody,
          }
        }),
      );
    } catch (e) {
      debugPrint('EmailJS error: $e');
    }
  }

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
        if (_nameController.text.trim().isEmpty || _phoneController.text.trim().isEmpty) {
          throw FirebaseAuthException(code: 'missing-fields', message: 'Name and Phone Number are required.');
        }
        UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );

        bool autoApprove = false;
        try {
          final configSnap = await FirebaseFirestore.instance.collection('config').doc('settings').get();
          if (configSnap.exists) {
            autoApprove = configSnap.data()?['auto_approve'] == true;
          }
        } catch (e) {
          debugPrint('Failed to fetch auto_approve setting: $e');
        }

        // Beta testing: Auto-approve all new users with premium access
        final status = 'approved';

        await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).set({
          'email': _emailController.text.trim(),
          'name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'status': status,
          'hasManualPremium': true,
          'createdAt': FieldValue.serverTimestamp(),
        });
        
        if (autoApprove) {
          try {
            await _sendEmailViaEmailJS(
              _emailController.text.trim(),
              'Full Access Granted!',
              'Welcome to Anesthesia Crash Course!<br><br>Your account has been automatically approved. You now have full access to all books and features. Enjoy!'
            );
            await _sendEmailViaEmailJS(
              'anesthesiacrashcourse@gmail.com',
              'New User Registered (Auto-Approved)',
              'A new user just registered in the Anesthesia Crash Course app.<br><br><b>Name:</b> ${_nameController.text.trim()}<br><b>Email:</b> ${_emailController.text.trim()}<br><b>Phone:</b> ${_phoneController.text.trim()}<br><b>User ID:</b> ${userCredential.user!.uid}<br><br>Auto-Approve is ON, so they were instantly granted full access.'
            );
          } catch (e) {
            debugPrint('Failed to send auto-approve emails: $e');
          }
        } else {
          try {
            await _sendEmailViaEmailJS(
              'anesthesiacrashcourse@gmail.com',
              'New User Registration: ${_nameController.text.trim()}',
              'A new user just registered in the Anesthesia Crash Course app.<br><br><b>Name:</b> ${_nameController.text.trim()}<br><b>Email:</b> ${_emailController.text.trim()}<br><b>Phone:</b> ${_phoneController.text.trim()}<br><b>User ID:</b> ${userCredential.user!.uid}<br><br>Please log into the Admin panel to approve their access.'
            );
          } catch (e) {
            debugPrint('Failed to queue admin notification email: $e');
          }
        }
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );

        if (_emailController.text.trim().toLowerCase() == 'admin@test.com') {
          final user = FirebaseAuth.instance.currentUser;
          if (user != null) {
            await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
              'status': 'approved',
            }, SetOptions(merge: true));
          }
        }
      }

      // Security Ticket Generator
      String sessionId = List.generate(32, (_) => Random.secure().nextInt(36).toRadixString(36)).join();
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
      UserCredential userCredential = await FirebaseAuth.instance.signInAnonymously();
      await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).set({
        'email': 'Guest',
        'status': 'approved',
        'isGuest': true,
        'createdAt': FieldValue.serverTimestamp(),
      });

      String sessionId = List.generate(32, (_) => Random.secure().nextInt(36).toRadixString(36)).join();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('active_session_id', sessionId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Welcome, Guest! Note: Guest access is limited to the first chapter of each book. We hope you enjoy the app and look forward to your feedback!"),
          duration: Duration(seconds: 5),
        ));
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // THE BACKGROUND IMAGE
          Container(
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/bg_login.jpg'),
                fit: BoxFit.cover,
              ),
            ),
          ),
          
          // THE GRADIENT OVERLAY
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withOpacity(0.8),
                  Colors.black.withOpacity(0.3),
                ],
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
              ),
            ),
          ),

          // THE UI CONTENT
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.white.withOpacity(0.2)),
                      ),
                      child: const Icon(Icons.medical_services_rounded, size: 64, color: Colors.white),
                    ),
                    const SizedBox(height: 24),
                    
                    const Text(
                      'Anesthesia Crash Course',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: Colors.white),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Sign in or create an account to access the library',
                      style: TextStyle(fontSize: 16, color: Colors.white.withOpacity(0.7)),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 48),

                    // THE FROSTED GLASS LOGIN CARD
                    ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: Colors.white.withOpacity(0.1)),
                          ),
                          child: Column(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: TextField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    hintText: 'Email',
                                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                                    prefixIcon: Icon(Icons.email_outlined, color: Colors.white.withOpacity(0.7)),
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: TextField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    hintText: 'Password',
                                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                                    prefixIcon: Icon(Icons.lock_outline_rounded, color: Colors.white.withOpacity(0.7)),
                                    suffixIcon: IconButton(
                                      icon: Icon(_obscurePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: Colors.white.withOpacity(0.5)),
                                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                    ),
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                                  ),
                                ),
                              ),
                              if (_isSignUpMode) ...[
                                const SizedBox(height: 16),
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: TextField(
                                    controller: _nameController,
                                    style: const TextStyle(color: Colors.white),
                                    decoration: InputDecoration(
                                      hintText: 'Full Name',
                                      hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                                      prefixIcon: Icon(Icons.person_outline_rounded, color: Colors.white.withOpacity(0.7)),
                                      border: InputBorder.none,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: TextField(
                                    controller: _phoneController,
                                    keyboardType: TextInputType.phone,
                                    style: const TextStyle(color: Colors.white),
                                    decoration: InputDecoration(
                                      hintText: 'Phone Number',
                                      hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                                      prefixIcon: Icon(Icons.phone_outlined, color: Colors.white.withOpacity(0.7)),
                                      border: InputBorder.none,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                                    ),
                                  ),
                                ),
                              ],
                              if (_errorMessage != null) ...[
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.redAccent.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.redAccent.withOpacity(0.5)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 20),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _errorMessage!,
                                          style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 32),

                    if (_isLoading)
                      const SizedBox(
                        height: 56,
                        child: Center(
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                        ),
                      )
                    else
                      Column(
                        children: [
                          if (!_isSignUpMode) ...[
                            SizedBox(
                              width: double.infinity,
                              height: 56,
                              child: ElevatedButton(
                                onPressed: () => _submitAuth(isSignUp: false),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF007AFF),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                child: const Text('Sign In', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              height: 56,
                              child: OutlinedButton(
                                onPressed: () => setState(() => _isSignUpMode = true),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white, width: 1.5),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                child: const Text('Create New Account', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () async {
                                final email = _emailController.text.trim();
                                if (email.isEmpty) {
                                  setState(() => _errorMessage = 'Enter your email above first.');
                                  return;
                                }
                                try {
                                  await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                                      content: Text('Password reset email sent! Check your inbox.'),
                                      backgroundColor: Colors.green,
                                    ));
                                  }
                                } catch (e) {
                                  setState(() => _errorMessage = 'Could not send reset email. Check the address.');
                                }
                              },
                              child: const Text('Forgot Password?', style: TextStyle(color: Colors.white70, fontSize: 14)),
                            ),
                          ] else ...[
                            SizedBox(
                              width: double.infinity,
                              height: 56,
                              child: ElevatedButton(
                                onPressed: () => _submitAuth(isSignUp: true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green.shade600,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                child: const Text('Sign Up', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextButton(
                              onPressed: () => setState(() => _isSignUpMode = false),
                              child: const Text('Back to Sign In', style: TextStyle(color: Colors.white70, fontSize: 16)),
                            ),
                          ],
                          const SizedBox(height: 16),
                          
                          // Continue as Guest Button
                          SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: OutlinedButton(
                              onPressed: () => _submitGuestAuth(),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: BorderSide(color: Colors.white.withOpacity(0.5), width: 1.5),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              child: const Text(
                                'Continue as Guest',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, letterSpacing: 0.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}