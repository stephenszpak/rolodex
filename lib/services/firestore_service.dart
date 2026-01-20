import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Future<void> upsertUserProfile(User user) async {
    final doc = _db.collection('users').doc(user.uid);
    final snap = await doc.get();
    if (!snap.exists) {
      await doc.set({
        'createdAt': FieldValue.serverTimestamp(),
        'isAnonymous': user.isAnonymous,
        'lastSignInAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } else {
      await doc.set({
        'isAnonymous': user.isAnonymous,
        'lastSignInAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }

  Future<void> saveTestCard(User user) async {
    final col = _db.collection('users').doc(user.uid).collection('collection');
    await col.add({
      'createdAt': FieldValue.serverTimestamp(),
      'source': 'test',
    });
  }
}

