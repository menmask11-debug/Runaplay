import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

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

class _ChatTabState extends State<ChatTab> {
  final _stream =
      _db.collection('chats').where('users', arrayContains: _me).snapshots();

  Future<void> _newChat() async {
    final text = await _ask(context, 'New chat', 'User ID');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chat')),
      floatingActionButton: FloatingActionButton(
          heroTag: 'chat',
          onPressed: _newChat,
          child: const Icon(Icons.add_comment)),
      body: StreamBuilder(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          // Sorted here so that no composite index is needed.
          int at(Map<String, dynamic> d) =>
              (d['updatedAt'] as Timestamp?)?.millisecondsSinceEpoch ??
              DateTime.now().millisecondsSinceEpoch;
          final docs = snap.data!.docs.toList()
            ..sort((a, b) => at(b.data()).compareTo(at(a.data())));
          if (docs.isEmpty) return const Center(child: Text('No chats yet'));
          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final d = docs[i].data();
              final other = List<String>.from(d['users'])
                  .firstWhere((u) => u != _me, orElse: () => _me);
              return FutureBuilder(
                key: ValueKey(other),
                future: _user(other),
                builder: (context, s) {
                  final u = s.data ?? {};
                  return ListTile(
                    leading: _avatar(_photo(u)),
                    title: Text(_name(u)),
                    subtitle: Text('${d['last'] ?? ''}',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () => openChat(context, other),
                  );
                },
              );
            },
          );
        },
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
