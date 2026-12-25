import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Series wali ID yahan se shuru hoti hai.
const int kFirstUserId = 100158;

/// Likhi hui ID ko Firestore wali value banata hai:
/// sada number -> int, baqi sab (ABC, dot, 007) -> String.
Object idValue(String text) {
  final t = text.trim();
  return RegExp(r'^(0|[1-9]\d{0,14})$').hasMatch(t) ? int.parse(t) : t;
}

/// User ko sirf ek dafa agla series number deta hai.
/// Profile (users/{uid}) banne ke baad hi chalta hai.
Future<void> ensureDisplayId() async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return;
  final db = FirebaseFirestore.instance;
  final userRef = db.collection('users').doc(user.uid);
  final counterRef = db.collection('counters').doc('users');
  bool hasId(Map<String, dynamic>? d) => '${d?['displayId'] ?? ''}'.isNotEmpty;
  try {
    for (var attempt = 0; attempt < 10; attempt++) {
      final u = await userRef.get();
      if (!u.exists || hasId(u.data())) return;
      final last = (await counterRef.get()).data()?['last'] as num?;
      var next = (last?.toInt() ?? 0) + 1;
      if (next < kFirstUserId) next = kFirstUserId;
      // admin ne jo number kisi ko diya ho usay chhor do
      while ((await db
              .collection('users')
              .where('displayId', whereIn: [next, '$next'])
              .limit(1)
              .get())
          .docs
          .isNotEmpty) {
        next++;
      }
      final done = await db.runTransaction<bool>((tx) async {
        final c = await tx.get(counterRef);
        final now = await tx.get(userRef);
        if (hasId(now.data())) return true;
        if ((c.data()?['last'] as num?) != last) return false;
        tx.set(counterRef, {'last': next}, SetOptions(merge: true));
        tx.set(userRef, {'displayId': next}, SetOptions(merge: true));
        return true;
      });
      if (done) return;
    }
  } catch (_) {
    // fail ho to agli dafa dobara koshish hogi
  }
}
