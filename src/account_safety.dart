import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

// users/{uid}/blocked/{dusra} -> block kiye hue log

FirebaseFirestore get _db => FirebaseFirestore.instance;
String? get _me => FirebaseAuth.instance.currentUser?.uid;

CollectionReference<Map<String, dynamic>> _blocked(String uid) =>
    _db.collection('users').doc(uid).collection('blocked');

/// Jinko maine block kiya, unki live list.
Stream<Set<String>> blockedStream() => _me == null
    ? Stream.value(<String>{})
    : _blocked(_me!).snapshots().map((s) => {for (final d in s.docs) d.id});

/// Dono mein se kisi ne bhi block kiya ho to true.
Future<bool> isBlockedBetween(String other) async {
  final me = _me;
  if (me == null) return false;
  for (final ref in [_blocked(me).doc(other), _blocked(other).doc(me)]) {
    try {
      if ((await ref.get()).exists) return true;
    } catch (_) {
      // rules ijazat na dein to agla check
    }
  }
  return false;
}

Future<void> blockUser(ScaffoldMessengerState? messenger, String uid) async {
  final me = _me;
  if (me == null || me == uid) return;
  try {
    await _blocked(me).doc(uid).set({'at': FieldValue.serverTimestamp()});
    messenger?.showSnackBar(const SnackBar(content: Text('User blocked')));
  } catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text('Block failed: $e')));
    return;
  }
  // dosti aur follow bhi khatam
  final users = _db.collection('users');
  for (final (col, mirror) in [
    ('friends', 'friends'),
    ('friendRequests', 'friendRequests'),
    ('following', 'followers'),
    ('followers', 'following'),
  ]) {
    try {
      await users.doc(me).collection(col).doc(uid).delete();
      await users.doc(uid).collection(mirror).doc(me).delete();
    } catch (_) {}
  }
}

class BlockedUsersPage extends StatelessWidget {
  const BlockedUsersPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Blocked Users')),
        body: StreamBuilder(
          stream: blockedStream(),
          builder: (context, s) {
            if (s.hasError) return const Center(child: Text('Load failed'));
            final ids = (s.data ?? {}).toList();
            if (ids.isEmpty) {
              return const Center(child: Text('No blocked users'));
            }
            return ListView(children: [
              for (final id in ids)
                FutureBuilder(
                  key: ValueKey(id),
                  future: _db.collection('users').doc(id).get(),
                  builder: (context, u) => ListTile(
                    leading: const Icon(Icons.person),
                    title: Text('${u.data?.data()?['name'] ?? 'User'}'),
                    trailing: TextButton(
                      onPressed: () => _blocked(_me!).doc(id).delete(),
                      child: const Text('Unblock'),
                    ),
                  ),
                ),
            ]);
          },
        ),
      );
}

/// Delete se pehle dobara login, warna Firebase account delete nahi karta.
Future<bool> _reauth(BuildContext context, User user) async {
  if (user.providerData.any((p) => p.providerId == 'google.com')) {
    final google = await GoogleSignIn().signIn();
    if (google == null) return false;
    final auth = await google.authentication;
    await user.reauthenticateWithCredential(GoogleAuthProvider.credential(
        idToken: auth.idToken, accessToken: auth.accessToken));
    return true;
  }
  final pass = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Enter your password'),
      content: TextField(controller: pass, obscureText: true),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel')),
        TextButton(
            onPressed: () => Navigator.pop(c, true), child: const Text('OK')),
      ],
    ),
  );
  if (ok != true) return false;
  await user.reauthenticateWithCredential(EmailAuthProvider.credential(
      email: user.email!, password: pass.text));
  return true;
}

Future<void> _deleteAll(Query<Map<String, dynamic>> query) async {
  try {
    for (final d in (await query.get()).docs) {
      await d.reference.delete();
    }
  } catch (e) {
    debugPrint('delete: $e');
  }
}

Future<void> _deleteData(String uid) async {
  final users = _db.collection('users');
  final me = users.doc(uid);

  // dusron ki lists se apna naam
  for (final (col, mirror) in [
    ('friends', 'friends'),
    ('following', 'followers'),
    ('followers', 'following'),
  ]) {
    try {
      for (final d in (await me.collection(col).get()).docs) {
        await users.doc(d.id).collection(mirror).doc(uid).delete();
      }
    } catch (e) {
      debugPrint('delete $col: $e');
    }
  }

  // apne bheje hue chat messages
  try {
    final chats = await _db
        .collection('chats')
        .where('users', arrayContains: uid)
        .get();
    for (final c in chats.docs) {
      await _deleteAll(
          c.reference.collection('messages').where('from', isEqualTo: uid));
    }
  } catch (e) {
    debugPrint('delete chats: $e');
  }

  await _deleteAll(_db.collection('moments').where('uid', isEqualTo: uid));
  await _deleteAll(_db.collection('devices').where('uid', isEqualTo: uid));

  for (final col in [
    'friends',
    'friendRequests',
    'following',
    'followers',
    'visitors',
    'bag',
    'private',
    'blocked',
  ]) {
    await _deleteAll(me.collection(col));
  }

  // apne kamre bhi (pin wale sirf owner hata sakta hai)
  await _deleteAll(_db.collection('rooms').where('hostId', isEqualTo: uid));

  // yeh fail ho to account delete nahi hoga.
  // deleted_users ke baghair rules profile delete nahi karne dete.
  final batch = _db.batch();
  batch.set(_db.collection('deleted_users').doc(uid),
      {'at': FieldValue.serverTimestamp()});
  batch.delete(me);
  await batch.commit();
}

Future<void> confirmDeleteAccount(BuildContext context) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return;
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Delete account?'),
      content: const Text(
          'Your profile, posts, coins and items will be permanently deleted. This cannot be undone.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel')),
        TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red))),
      ],
    ),
  );
  if (yes != true || !context.mounted) return;
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    if (!await _reauth(context, user)) return;
    if (!context.mounted) return;
    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()));
    try {
      await _deleteData(user.uid);
      await user.delete();
      await GoogleSignIn().signOut();
      navigator.popUntil((r) => r.isFirst);
    } catch (_) {
      navigator.pop(); // loading band
      rethrow;
    }
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Delete failed: $e')));
  }
}
