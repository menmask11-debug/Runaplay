import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'account_safety.dart';
import 'theme.dart';
import 'user_id.dart';

FirebaseFirestore get _db => FirebaseFirestore.instance;
String get _me => FirebaseAuth.instance.currentUser!.uid;

Future<Map<String, dynamic>> _user(String uid) async =>
    (await _db.collection('users').doc(uid).get()).data() ?? {};

String _name(Map<String, dynamic> u) => '${u['name'] ?? 'User'}';

String _photo(Map<String, dynamic> u) {
  final p = '${u['photoUrl'] ?? ''}';
  return p.isNotEmpty ? p : '${u['photo'] ?? ''}';
}

Widget _avatar(String url) => CircleAvatar(
      backgroundImage: url.isEmpty ? null : NetworkImage(url),
      child: url.isEmpty ? const Icon(Icons.person) : null,
    );

void _toast(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

Future<String?> _ask(BuildContext context, String title, String hint,
    {int lines = 1}) {
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        maxLines: lines,
        maxLength: 500,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(c, ctrl.text.trim()),
            child: const Text('OK')),
      ],
    ),
  );
}

// ---------------- MOMENTS ----------------
class MomentsTab extends StatefulWidget {
  const MomentsTab({super.key});
  @override
  State<MomentsTab> createState() => _MomentsTabState();
}

class _MomentsTabState extends State<MomentsTab> {
  final _stream = _db
      .collection('moments')
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots();

  Future<void> _post() async {
    final text = await _ask(context, 'New moment', 'What is on your mind?',
        lines: 4);
    if (text == null || text.isEmpty) return;
    try {
      final u = await _user(_me);
      await _db.collection('moments').add({
        'uid': _me,
        'name': _name(u),
        'photo': _photo(u),
        'text': text,
        'likes': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (mounted) _toast(context, 'Post failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Moments')),
      floatingActionButton: FloatingActionButton(
          heroTag: 'moment', onPressed: _post, child: const Icon(Icons.edit)),
      body: StreamBuilder(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('No moments yet'));
          }
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 90),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final m = docs[i].data();
              final likes = List<String>.from(m['likes'] ?? []);
              final liked = likes.contains(_me);
              return Card(
                color: kRoyal,
                margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: Column(children: [
                  ListTile(
                    leading: _avatar('${m['photo'] ?? ''}'),
                    title: Text('${m['name'] ?? ''}'),
                    subtitle: Text('${m['text'] ?? ''}'),
                    trailing: m['uid'] == _me
                        ? IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => docs[i].reference.delete())
                        : IconButton(
                            icon: const Icon(Icons.chat_bubble_outline),
                            onPressed: () => openChat(context, '${m['uid']}')),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: Icon(liked ? Icons.favorite : Icons.favorite_border,
                          color: kGold),
                      label: Text('${likes.length}'),
                      onPressed: () => docs[i].reference.update({
                        'likes': liked
                            ? FieldValue.arrayRemove([_me])
                            : FieldValue.arrayUnion([_me])
                      }),
                    ),
                  ),
                ]),
              );
            },
          );
        },
      ),
    );
  }
}

// ---------------- CHAT ----------------
void openChat(BuildContext context, String otherUid) {
  if (otherUid == _me) return;
  Navigator.push(context,
      MaterialPageRoute(builder: (_) => ChatScreen(otherUid: otherUid)));
}

class ChatTab extends StatefulWidget {
  const ChatTab({super.key});
  @override
  State<ChatTab> createState() => _ChatTabState();
}

const _ink = Color(0xFF0A4A0A);

class _ChatTabState extends State<ChatTab> {
  int _page = 0; // 0 = Message, 1 = Friends
  final _chats =
      _db.collection('chats').where('users', arrayContains: _me).snapshots();
  final _friends =
      _db.collection('users').doc(_me).collection('friends').snapshots();

  /// New Friends: ID se user dhoond kar chat kholta hai.
  Future<void> _findUser() async {
    final text = await _ask(context, 'New Friends', 'User ID');
    if (text == null || text.isEmpty) return;
    try {
      final users = _db.collection('users');
      var q = await users
          .where('displayId', isEqualTo: idValue(text))
          .limit(1)
          .get();
      if (q.docs.isEmpty) {
        q = await users.where('displayId', isEqualTo: text).limit(1).get();
      }
      if (!mounted) return;
      if (q.docs.isEmpty) return _toast(context, 'User not found');
      openChat(context, q.docs.first.id);
    } catch (e) {
      if (mounted) _toast(context, '$e');
    }
  }

  // s = screen width / screenshot width, taake size screenshot jaisa rahe.
  Widget _tabLabel(String text, int i, double s) {
    final on = _page == i;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _page = i),
      child: Column(children: [
        SizedBox(
          height: 72 * s,
          child: Center(
            child: Text(text,
                style: TextStyle(
                    fontSize: (on ? 55 : 48) * s,
                    fontWeight: on ? FontWeight.w800 : FontWeight.w400,
                    color: on ? _ink : const Color(0xFF1B6B1B))),
          ),
        ),
        Container(
          width: 95 * s,
          height: 10 * s,
          decoration: on
              ? BoxDecoration(
                  border: Border(
                      bottom: BorderSide(
                          color: const Color(0xFF2FA52F), width: 6 * s)),
                  borderRadius: BorderRadius.vertical(
                      bottom: Radius.elliptical(48 * s, 10 * s)),
                )
              : null,
        ),
      ]),
    );
  }

  Widget _row(String icon, String title, double s,
      {required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(36 * s, 14 * s, 36 * s, 14 * s),
        child: Row(children: [
          Image.asset(icon, width: 116 * s, height: 116 * s),
          SizedBox(width: 30 * s),
          Text(title,
              style: TextStyle(
                  fontSize: 34 * s, fontWeight: FontWeight.w700, color: _ink)),
        ]),
      ),
    );
  }

  Widget _userTile(String uid, String? subtitle) {
    return FutureBuilder(
      key: ValueKey(uid),
      future: _user(uid),
      builder: (context, snap) {
        final u = snap.data ?? {};
        return ListTile(
          leading: _avatar(_photo(u)),
          title: Text(_name(u),
              style:
                  const TextStyle(color: _ink, fontWeight: FontWeight.w700)),
          subtitle: subtitle == null
              ? null
              : Text(subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF4B6B4B))),
          onTap: () => openChat(context, uid),
        );
      },
    );
  }

  List<Widget> _messagePage(double s) => [
        _row('msg_bell.png', 'Notification', s,
            onTap: () => _toast(context, 'Notification is coming soon')),
        _row('msg_support.png', 'Official Support', s,
            onTap: () => _toast(context, 'Official Support is coming soon')),
        StreamBuilder(
          stream: blockedStream(),
          builder: (context, blocked) => StreamBuilder(
          stream: _chats,
          builder: (context, snap) {
            if (snap.hasError) return Text('${snap.error}');
            int at(Map<String, dynamic> d) =>
                (d['updatedAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                DateTime.now().millisecondsSinceEpoch;
            final docs = (snap.data?.docs ?? []).toList()
              ..sort((a, b) => at(b.data()).compareTo(at(a.data())));
            return Column(children: [
              for (final d in docs)
                if (!List<String>.from(d.data()['users'])
                    .any((u) => blocked.data?.contains(u) ?? false))
                  _userTile(
                    List<String>.from(d.data()['users'])
                        .firstWhere((u) => u != _me, orElse: () => _me),
                    '${d.data()['last'] ?? ''}'),
            ]);
          },
        )),
      ];

  List<Widget> _friendsPage(double s) => [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 38 * s),
          child: Material(
            color: const Color(0xD9E3FACB),
            borderRadius: BorderRadius.circular(36 * s),
            child: InkWell(
              borderRadius: BorderRadius.circular(36 * s),
              onTap: _findUser,
              child: SizedBox(
                height: 134 * s,
                child: Row(children: [
                  SizedBox(width: 22 * s),
                  Image.asset('msg_newfriends.png', width: 88 * s),
                  SizedBox(width: 20 * s),
                  Expanded(
                    child: Text('New Friends',
                        style: TextStyle(
                            fontSize: 35 * s,
                            fontWeight: FontWeight.w700,
                            color: _ink)),
                  ),
                  Icon(Icons.chevron_right,
                      size: 60 * s, color: const Color(0xFF4CBF3A)),
                  SizedBox(width: 30 * s),
                ]),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(44 * s, 48 * s, 44 * s, 16 * s),
          child: Text('My Friends',
              style: TextStyle(
                  fontSize: 43 * s, fontWeight: FontWeight.w800, color: _ink)),
        ),
        StreamBuilder(
          stream: _friends,
          builder: (context, snap) {
            final docs = snap.data?.docs ?? [];
            if (docs.isNotEmpty) {
              return Column(
                  children: [for (final d in docs) _userTile(d.id, null)]);
            }
            return Padding(
              padding: EdgeInsets.only(top: 360 * s, bottom: 40 * s),
              child: Column(children: [
                Image.asset('msg_empty.png', width: 258 * s),
                SizedBox(height: 40 * s),
                Text('no data',
                    style: TextStyle(
                        fontSize: 36 * s, color: const Color(0xFF1B6B1B))),
              ]),
            );
          },
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.sizeOf(context).width / 841;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark
          .copyWith(statusBarColor: Colors.transparent),
      child: Material(
        color: const Color(0xFFFAFFF7),
        child: Stack(children: [
          Image.asset('msg_header.png',
              width: double.infinity, fit: BoxFit.fitWidth),
          SafeArea(
            child: ListView(
              padding: EdgeInsets.only(top: 50 * s),
              children: [
                Padding(
                  padding: EdgeInsets.only(left: 38 * s),
                  child: Row(children: [
                    _tabLabel('Message', 0, s),
                    SizedBox(width: 64 * s),
                    _tabLabel('Friends', 1, s),
                  ]),
                ),
                SizedBox(height: 30 * s),
                ...(_page == 0 ? _messagePage(s) : _friendsPage(s)),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  final String otherUid;
  const ChatScreen({super.key, required this.otherUid});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _ctrl = TextEditingController();
  late final List<String> _ids = [_me, widget.otherUid]..sort();
  late final _chat = _db.collection('chats').doc(_ids.join('_'));
  late final _messages = _chat
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots();
  late final _other = _user(widget.otherUid);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    if (await isBlockedBetween(widget.otherUid)) {
      if (mounted) _toast(context, 'You cannot message this user');
      return;
    }
    _ctrl.clear();
    final batch = _db.batch()
      ..set(_chat, {
        'users': _ids,
        'last': text,
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..set(_chat.collection('messages').doc(), {
        'from': _me,
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
      });
    try {
      await batch.commit();
    } catch (e) {
      if (!mounted) return;
      _ctrl.text = text;
      _toast(context, 'Send failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: FutureBuilder(
            future: _other,
            builder: (context, s) => Text(_name(s.data ?? {}))),
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: StreamBuilder(
              stream: _messages,
              builder: (context, snap) {
                if (snap.hasError) return Center(child: Text('${snap.error}'));
                final docs = snap.data?.docs ?? [];
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final m = docs[i].data();
                    final mine = m['from'] == _me;
                    return Align(
                      alignment:
                          mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.all(10),
                        constraints: const BoxConstraints(maxWidth: 270),
                        decoration: BoxDecoration(
                          color: mine ? kGold : kRoyal,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text('${m['text'] ?? ''}',
                            style: TextStyle(
                                color: mine ? kDeep : Colors.white)),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  maxLength: 500,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(
                      hintText: 'Message', counterText: ''),
                ),
              ),
              IconButton(onPressed: _send, icon: const Icon(Icons.send)),
            ]),
          ),
        ]),
      ),
    );
  }
}
