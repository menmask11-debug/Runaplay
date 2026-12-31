import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'account_safety.dart';

// users/{uid}/friends/{dost}            -> pakke dost
// users/{uid}/friendRequests/{bhejne wala} -> aayi hui request

FirebaseFirestore get _db => FirebaseFirestore.instance;
String? get _me => FirebaseAuth.instance.currentUser?.uid;

DocumentReference<Map<String, dynamic>> _ref(
        String owner, String col, String other) =>
    _db.collection('users').doc(owner).collection(col).doc(other);

void _say(ScaffoldMessengerState? m, String text) =>
    m?.showSnackBar(SnackBar(content: Text(text)));

/// Request bhejta hai. Agar samne wala pehle hi bhej chuka ho to accept karta hai.
Future<void> addFriend(BuildContext context, String uid) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final me = _me;
  if (me == null || me == uid) return;
  try {
    if ((await _ref(me, 'friends', uid).get()).exists) return;
    final data = {'at': FieldValue.serverTimestamp()};
    if ((await _ref(me, 'friendRequests', uid).get()).exists) {
      final batch = _db.batch();
      batch.set(_ref(me, 'friends', uid), data);
      batch.set(_ref(uid, 'friends', me), data);
      batch.delete(_ref(me, 'friendRequests', uid));
      batch.delete(_ref(uid, 'friendRequests', me));
      await batch.commit();
      _say(messenger, 'You are now friends');
    } else {
      await _ref(uid, 'friendRequests', me).set(data);
      _say(messenger, 'Friend request sent');
    }
  } catch (e) {
    _say(messenger, 'Friend request failed: $e');
  }
}

/// Dosti aur dono taraf ki request khatam karta hai.
Future<void> _removeFriend(ScaffoldMessengerState? messenger, String uid) async {
  final me = _me;
  if (me == null) return;
  try {
    final batch = _db.batch();
    batch.delete(_ref(me, 'friends', uid));
    batch.delete(_ref(uid, 'friends', me));
    batch.delete(_ref(me, 'friendRequests', uid));
    batch.delete(_ref(uid, 'friendRequests', me));
    await batch.commit();
    _say(messenger, 'Removed');
  } catch (e) {
    _say(messenger, 'Failed: $e');
  }
}

/// builder ko live halat deta hai: 'friends', 'sent', 'received' ya 'none'.
class FriendState extends StatefulWidget {
  final String uid;
  final Widget Function(BuildContext context, String state) builder;
  const FriendState({super.key, required this.uid, required this.builder});

  @override
  State<FriendState> createState() => _FriendStateState();
}

class _FriendStateState extends State<FriendState> {
  late final _friend = _ref(_me ?? '_', 'friends', widget.uid).snapshots();
  late final _sent = _ref(widget.uid, 'friendRequests', _me ?? '_').snapshots();
  late final _received =
      _ref(_me ?? '_', 'friendRequests', widget.uid).snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _friend,
        builder: (_, f) => StreamBuilder(
          stream: _sent,
          builder: (_, s) => StreamBuilder(
            stream: _received,
            builder: (context, r) => widget.builder(
              context,
              f.data?.exists == true
                  ? 'friends'
                  : r.data?.exists == true
                      ? 'received'
                      : s.data?.exists == true
                          ? 'sent'
                          : 'none',
            ),
          ),
        ),
      );
}

/// Profile ke teen nuqton wala menu.
void showUserMenu(BuildContext context, String uid) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  showModalBottomSheet<void>(
    context: context,
    builder: (sheet) {
      Widget item(IconData icon, String label, VoidCallback onTap) => ListTile(
            leading: Icon(icon),
            title: Text(label),
            onTap: () {
              Navigator.pop(sheet);
              onTap();
            },
          );

      return SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          item(Icons.copy, 'Copy ID', () async {
            try {
              final d = await _db.collection('users').doc(uid).get();
              final id = '${d.data()?['displayId'] ?? ''}';
              if (id.isEmpty) return _say(messenger, 'ID not found');
              await Clipboard.setData(ClipboardData(text: id));
              _say(messenger, 'ID copied');
            } catch (e) {
              _say(messenger, 'Failed: $e');
            }
          }),
          item(Icons.person_remove, 'Unfriend / Cancel request',
              () => _removeFriend(messenger, uid)),
          item(Icons.block, 'Block', () => blockUser(messenger, uid)),
          item(Icons.flag_outlined, 'Report', () async {
            try {
              await _db.collection('reports').add({
                'from': _me,
                'user': uid,
                'at': FieldValue.serverTimestamp(),
              });
              _say(messenger, 'Report sent');
            } catch (e) {
              _say(messenger, 'Report failed: $e');
            }
          }),
        ]),
      );
    },
  );
}
