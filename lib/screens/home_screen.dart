import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/firestore_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _auth = AuthService();
  final _firestore = FirestoreService();
  bool _busy = false;

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _saveTestCard() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnack('Not signed in');
      return;
    }
    setState(() => _busy = true);
    try {
      await _firestore.saveTestCard(user);
      _showSnack('Saved test card');
    } catch (e) {
      _showSnack('Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upsertProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnack('Not signed in');
      return;
    }
    setState(() => _busy = true);
    try {
      await _firestore.upsertUserProfile(user);
      _showSnack('Profile upserted');
    } catch (e) {
      _showSnack('Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await _auth.signOut();
    } catch (e) {
      _showSnack('Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rolodex - Home'),
        actions: [
          TextButton(
            onPressed: _busy ? null : _signOut,
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (user != null)
                Text('UID: ${user.uid}\nAnonymous: ${user.isAnonymous}')
              else
                const Text('No user'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _saveTestCard,
                child: const Text('Save test card to collection'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : _upsertProfile,
                child: const Text('Create/Upsert user profile'),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () async {
                  final result = await Navigator.of(context).pushNamed('/scan');
                  if (result is List<int>) {
                    _showSnack('Scan accepted: ${result.length} bytes');
                  }
                },
                icon: const Icon(Icons.document_scanner),
                label: const Text('Scan Card'),
              ),
              if (_busy) const Padding(
                padding: EdgeInsets.only(top: 16.0),
                child: CircularProgressIndicator(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
