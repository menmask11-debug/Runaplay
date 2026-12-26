import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'rainbow_text.dart';
import 'user_profile_view.dart';

final _users = FirebaseFirestore.instance.collection('users');
String? get _me => FirebaseAuth.instance.currentUser?.uid;

/// Kisi aur ki profile kholne par us ke visitors mein naam likhta hai.
Future<void> recordVisit(String uid) async {
  final me = _me;
  if (me == null || me == uid) return;
  try {
    await _users.doc(uid).collection('visitors').doc(me).set(
        {'at': FieldValue.serverTimestamp()});
  } catch (_) {}
}

/// Follow / Unfollow
Future<void> toggleFollow(BuildContext context, String uid) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final me = _me;
  if (me == null || me == uid) return;
  try {
    final mine = _users.doc(me).collection('following').doc(uid);
    final theirs = _users.doc(uid).collection('followers').doc(me);
    final batch = FirebaseFirestore.instance.batch();
    if ((await mine.get()).exists) {
      batch.delete(mine);
      batch.delete(theirs);
    } else {
      final data = {'at': FieldValue.serverTimestamp()};
      batch.set(mine, data);
      batch.set(theirs, data);
    }
    await batch.commit();
  } catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text('Follow nahi hua: $e')));
  }
}

/// "Follow" ya "Following", live
class FollowLabel extends StatelessWidget {
  final String uid;
  final TextStyle? style;
  const FollowLabel({super.key, required this.uid, this.style});

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _users.doc(_me).collection('following').doc(uid).snapshots(),
        builder: (_, s) => Text(
            s.data?.exists == true ? 'Following' : 'Follow',
            style: style),
      );
}

/// Visitors | Following | Followers. Tap karne par list khulti hai.
class ProfileStats extends StatelessWidget {
  final String uid;
  const ProfileStats({super.key, required this.uid});

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (kind, label) in const [
          ('visitors', 'Visitors'),
          ('following', 'Following'),
          ('followers', 'Followers'),
        ])
          Expanded(
            child: InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      _PeoplePage(uid: uid, kind: kind, title: label))),
              child: StreamBuilder(
                stream: _users.doc(uid).collection(kind).snapshots(),
                builder: (_, s) => Column(children: [
                  Text('${s.data?.docs.length ?? 0}',
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87)),
                  Text(label,
                      style:
                          const TextStyle(fontSize: 12, color: Colors.grey)),
                ]),
              ),
            ),
          ),
      ]);
}

class _PeoplePage extends StatelessWidget {
  final String uid, kind, title;
  const _PeoplePage(
      {required this.uid, required this.kind, required this.title});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: StreamBuilder(
          stream: _users
              .doc(uid)
              .collection(kind)
              .orderBy('at', descending: true)
              .snapshots(),
          builder: (_, s) {
            if (s.hasError) {
              return const Center(child: Text('List load nahi hui'));
            }
            final docs = s.data?.docs ?? [];
            if (docs.isEmpty) return const Center(child: Text('No one yet'));
            return ListView.builder(
              itemCount: docs.length,
              itemBuilder: (context, i) => FutureBuilder(
                future: _users.doc(docs[i].id).get(),
                builder: (_, u) {
                  final d = u.data?.data() ?? {};
                  final photo = '${d['photoUrl'] ?? ''}';
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage:
                          photo.isNotEmpty ? NetworkImage(photo) : null,
                      child:
                          photo.isEmpty ? const Icon(Icons.person) : null,
                    ),
                    title: RainbowText('${d['name'] ?? '...'}',
                        enabled: isSpecialId(d['displayId'])),
                    subtitle: Text('ID:${d['displayId'] ?? '...'}'),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) =>
                            UserFullProfilePage(uid: docs[i].id))),
                  );
                },
              ),
            );
          },
        ),
      );
}
