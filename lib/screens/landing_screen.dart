import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/firestore_service.dart';

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  final _auth = AuthService();
  final _firestore = FirestoreService();

  bool _busy = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _authErrorMessage(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'operation-not-allowed':
          return 'Anonymous sign-in is disabled. Enable it in Firebase Console → Authentication → Sign-in method → Anonymous.';
        case 'invalid-email':
          return 'Invalid email format.';
        case 'weak-password':
          return 'Password is too weak.';
        case 'email-already-in-use':
          return 'Email already in use.';
        case 'user-not-found':
        case 'wrong-password':
          return 'Invalid email or password.';
        default:
          return e.message ?? e.code;
      }
    }
    return e.toString();
  }

  void _showError(Object e) {
    if (!mounted) return;
    final msg = _authErrorMessage(e);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Future<void> _handleAnon() async {
    setState(() => _busy = true);
    try {
      final cred = await _auth.signInAnonymously();
      await _firestore.upsertUserProfile(cred.user!);
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleSignUp() async {
    setState(() => _busy = true);
    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final cred = await _auth.signUpEmail(email, password);
      await _firestore.upsertUserProfile(cred.user!);
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleSignIn() async {
    setState(() => _busy = true);
    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final cred = await _auth.signInEmail(email, password);
      await _firestore.upsertUserProfile(cred.user!);
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleSignOut() async {
    setState(() => _busy = true);
    try {
      await _auth.signOut();
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rolodex - Landing')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton(
                      onPressed: _busy ? null : _handleSignUp,
                      child: const Text('Sign up with Email/Password'),
                    ),
                    OutlinedButton(
                      onPressed: _busy ? null : _handleSignIn,
                      child: const Text('Sign in with Email/Password'),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _handleAnon,
                      child: const Text('Continue as Guest'),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                StreamBuilder<User?>(
                  stream: FirebaseAuth.instance.authStateChanges(),
                  builder: (context, snapshot) {
                    final user = snapshot.data;
                    if (user == null) return const SizedBox.shrink();
                    return Column(
                      children: [
                        Text('Signed in as: ${user.uid} (${user.isAnonymous ? 'guest' : 'email'})'),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _busy ? null : _handleSignOut,
                          child: const Text('Sign out'),
                        ),
                      ],
                    );
                  },
                ),
                if (_busy) const Padding(
                  padding: EdgeInsets.only(top: 16.0),
                  child: CircularProgressIndicator(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
