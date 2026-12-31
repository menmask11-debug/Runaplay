import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'account_safety.dart';
import 'social_stats.dart';
import 'user_profile_view.dart';

const _green = Color(0xFF0A6B0A);
const _bright = Color(0xFF079607);
const _bg = Color(0xFFF2FCE2);
const _soft = Color(0xFFDDF9B8);

FirebaseFirestore get _db => FirebaseFirestore.instance;
String get _me => FirebaseAuth.instance.currentUser!.uid;

final Map<String, Uint8List> _cache = {};
Uint8List _bytes(String v) => _cache.putIfAbsent(v, () => base64Decode(v));

ImageProvider? _dp(String v) => v.isEmpty
    ? null
    : v.startsWith('data:')
        ? MemoryImage(_bytes(v.substring(v.indexOf(',') + 1)))
        : NetworkImage(v) as ImageProvider;

void _say(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

/// Charon konon ke pattay.
List<Widget> _leaves(bool top) => [
      for (final left in const [true, false])
        Positioned(
          top: top ? 0 : null,
          bottom: top ? null : 0,
          left: left ? 0 : null,
          right: left ? null : 0,
          child: IgnorePointer(
            child: Transform.flip(
              flipY: top,
              child: Image.asset(
                  left ? 'cm_leaf_left.png' : 'cm_leaf_right.png',
                  width: 58),
            ),
          ),
        ),
    ];

class CommunityTab extends StatefulWidget {
  const CommunityTab({super.key});
  @override
  State<CommunityTab> createState() => _CommunityTabState();
}

class _CommunityTabState extends State<CommunityTab> {
  int _tab = 1; // 0 Nearby, 1 Recommend, 2 Focus
  final _posts = _db
      .collection('moments')
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots();
  final _mine = _db.collection('users').doc(_me).snapshots();
  final _following =
      _db.collection('users').doc(_me).collection('following').snapshots();
  final Map<String, Future<DocumentSnapshot<Map<String, dynamic>>>> _users = {};

  Widget _tabLabel(String text, int i) => GestureDetector(
        onTap: () => setState(() => _tab = i),
        child: Padding(
          padding: const EdgeInsets.only(right: 22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(text,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _tab == i ? _bright : _green.withOpacity(.7))),
            const SizedBox(height: 8),
            Container(
                width: 60,
                height: 3,
                color: _tab == i ? _bright : Colors.transparent),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Material(
        color: _bg,
        child: Stack(children: [
          Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 26, 16, 6),
              child: Row(children: [
                _tabLabel('Nearby', 0),
                _tabLabel('Recommend', 1),
                _tabLabel('Focus', 2),
              ]),
            ),
            Expanded(child: _list()),
          ]),
          ..._leaves(true),
          Positioned(
            right: 16,
            bottom: 16,
            child: GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const CreatePostPage())),
              child: Image.asset('cm_plus.png', width: 62),
            ),
          ),
        ]),
      );

  late final _blockedIds = blockedStream().asBroadcastStream();
  Set<String> _hidden = {};

  Widget _list() => StreamBuilder(
        stream: _blockedIds,
        builder: (_, b) {
          _hidden = b.data ?? _hidden;
          return _feed();
        },
      );

  Widget _feed() => StreamBuilder(
        stream: _mine,
        builder: (_, me) => StreamBuilder(
          stream: _following,
          builder: (_, f) => StreamBuilder(
            stream: _posts,
            builder: (context, p) {
              if (p.hasError) return const Center(child: Text('Load failed'));
              if (!p.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final country = '${me.data?.data()?['country'] ?? ''}';
              final follows = {for (final d in f.data?.docs ?? []) d.id};
              final docs = p.data!.docs.where((d) {
                if (_hidden.contains(d.data()['uid'])) return false;
                if (_tab == 1) return true;
                if (_tab == 2) return follows.contains(d.data()['uid']);
                return country.isNotEmpty && d.data()['country'] == country;
              }).toList();
              if (docs.isEmpty) {
                return Center(
                    child: Text(_tab == 0 && country.isEmpty
                        ? 'Set your region in your profile'
                        : 'No posts yet'));
              }
              return ListView.separated(
                padding: const EdgeInsets.only(bottom: 90),
                itemCount: docs.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (_, i) => _post(docs[i]),
              );
            },
          ),
        ),
      );

  Widget _post(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data();
    final uid = '${m['uid']}';
    final likes = List<String>.from(m['likes'] ?? []);
    final comments = List.from(m['comments'] ?? []);
    final images = List<String>.from(m['images'] ?? []);
    final at = (m['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    String two(int n) => '$n'.padLeft(2, '0');
    void profile() => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => UserFullProfilePage(uid: uid)));

    return Padding(
      key: ValueKey(doc.id),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FutureBuilder(
          future: _users.putIfAbsent(
              uid, () => _db.collection('users').doc(uid).get()),
          builder: (_, s) {
            final u = s.data?.data() ?? {};
            final photo = '${u['photoUrl'] ?? m['photo'] ?? ''}';
            final born = DateTime.tryParse('${u['birthday'] ?? ''}');
            var age = born == null ? null : DateTime.now().year - born.year;
            final now = DateTime.now();
            if (born != null &&
                (now.month < born.month ||
                    (now.month == born.month && now.day < born.day))) {
              age = age! - 1;
            }
            return Row(children: [
              GestureDetector(
                onTap: profile,
                child: CircleAvatar(
                  radius: 26,
                  backgroundImage: _dp(photo),
                  child: photo.isEmpty ? const Icon(Icons.person) : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: Text('${u['name'] ?? m['name'] ?? ''}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 16)),
                        ),
                        if (age != null)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              color: u['gender'] == 'Female'
                                  ? const Color(0xFFE77FB8)
                                  : const Color(0xFF1088F0),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text('$age',
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12)),
                          ),
                      ]),
                      Text(
                          '${two(at.month)}-${two(at.day)} ${two(at.hour)}:${two(at.minute)}',
                          style: const TextStyle(color: _green, fontSize: 12)),
                    ]),
              ),
              if (uid != _me)
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _bright),
                  onPressed: () => toggleFollow(context, uid),
                  child: StreamBuilder(
                    stream: _db
                        .collection('users')
                        .doc(_me)
                        .collection('following')
                        .doc(uid)
                        .snapshots(),
                    builder: (_, f) => Text(
                        f.data?.exists == true ? '✓ Following' : '+ Follow'),
                  ),
                ),
            ]);
          },
        ),
        if ('${m['text'] ?? ''}'.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text('${m['text']}',
                style:
                    const TextStyle(fontSize: 16, color: Color(0xFF0B2A0B))),
          ),
        if (images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final img in images)
                GestureDetector(
                  onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => Dialog(
                          child: InteractiveViewer(
                              child: Image.memory(_bytes(img))))),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.memory(_bytes(img),
                        width: 105,
                        height: 180,
                        fit: BoxFit.cover,
                        gaplessPlayback: true),
                  ),
                ),
            ]),
          ),
        Row(children: [
          TextButton.icon(
            icon: Opacity(
                opacity: likes.contains(_me) ? 1 : .45,
                child: Image.asset('cm_like.png', width: 28)),
            label: Text('${likes.length}',
                style: const TextStyle(color: _green)),
            onPressed: () => doc.reference.update({
              'likes': likes.contains(_me)
                  ? FieldValue.arrayRemove([_me])
                  : FieldValue.arrayUnion([_me])
            }),
          ),
          TextButton.icon(
            icon: Image.asset('cm_comment.png', width: 28),
            label: Text('${comments.length}',
                style: const TextStyle(color: _green)),
            onPressed: () => _comments(doc.reference),
          ),
          const Spacer(),
          PopupMenuButton<int>(
            icon: const Icon(Icons.more_horiz, color: _bright),
            onSelected: (_) async {
              try {
                if (uid == _me) {
                  await doc.reference.delete();
                } else {
                  await _db.collection('reports').add({
                    'from': _me,
                    'user': uid,
                    'post': doc.id,
                    'at': FieldValue.serverTimestamp(),
                  });
                  if (mounted) _say(context, 'Report sent');
                }
              } catch (e) {
                if (mounted) _say(context, 'Failed: $e');
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                  value: 1, child: Text(uid == _me ? 'Delete' : 'Report')),
            ],
          ),
        ]),
      ]),
    );
  }

  void _comments(DocumentReference<Map<String, dynamic>> ref) {
    final text = TextEditingController();
    final stream = ref.snapshots();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(sheet).viewInsets.bottom),
        child: SizedBox(
          height: 380,
          child: Column(children: [
            Expanded(
              child: StreamBuilder(
                stream: stream,
                builder: (_, s) => ListView(children: [
                  for (final c
                      in List.from(s.data?.data()?['comments'] ?? []))
                    ListTile(
                        title: Text('${c['name']}'),
                        subtitle: Text('${c['text']}')),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextField(
                controller: text,
                maxLength: 200,
                decoration: InputDecoration(
                  hintText: 'Write a comment',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.send),
                    onPressed: () async {
                      final t = text.text.trim();
                      if (t.isEmpty) return;
                      text.clear();
                      try {
                        final u =
                            await _db.collection('users').doc(_me).get();
                        await ref.update({
                          'comments': FieldValue.arrayUnion([
                            {
                              'uid': _me,
                              'name': '${u.data()?['name'] ?? 'User'}',
                              'text': t,
                              'at': Timestamp.now(),
                            }
                          ])
                        });
                      } catch (e) {
                        if (mounted) _say(context, 'Failed: $e');
                      }
                    },
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------- CREATE POST ----------------
class CreatePostPage extends StatefulWidget {
  const CreatePostPage({super.key});
  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  final _text = TextEditingController();
  final List<String> _images = [];
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _insert(String s) {
    if (_text.text.length + s.length > 1000) return;
    final sel = _text.selection;
    final start = sel.isValid ? sel.start : _text.text.length;
    final end = sel.isValid ? sel.end : _text.text.length;
    _text.value = TextEditingValue(
      text: _text.text.replaceRange(start, end, s),
      selection: TextSelection.collapsed(offset: start + s.length),
    );
  }

  Future<void> _pick() async {
    if (_images.length >= 3) return _say(context, 'Maximum 3 photos');
    final x = await ImagePicker().pickImage(
        source: ImageSource.gallery, maxWidth: 800, imageQuality: 55);
    if (x == null) return;
    final b = base64Encode(await x.readAsBytes());
    if (!mounted) return;
    // Firestore ki ek post 1 MB se bari nahi ho sakti
    if (_images.fold(b.length, (n, e) => n + e.length) > 900000) {
      return _say(context, 'Photo is too large');
    }
    setState(() => _images.add(b));
  }

  void _emoji() => showModalBottomSheet<void>(
        context: context,
        builder: (sheet) => Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(spacing: 14, runSpacing: 14, children: [
            for (final e in const [
              '😀', '😂', '😍', '🥰', '😎', '😢', '😡', '🤔', '👍', '👏',
              '🙏', '🔥', '❤️', '💚', '🎉', '🦁', '🌹', '✨', '📢', '💬'
            ])
              GestureDetector(
                onTap: () {
                  Navigator.pop(sheet);
                  _insert(e);
                },
                child: Text(e, style: const TextStyle(fontSize: 30)),
              ),
          ]),
        ),
      );

  Future<void> _post() async {
    final t = _text.text.trim();
    if (_busy || (t.isEmpty && _images.isEmpty)) return;
    setState(() => _busy = true);
    try {
      final u = (await _db.collection('users').doc(_me).get()).data() ?? {};
      await _db.collection('moments').add({
        'uid': _me,
        'name': '${u['name'] ?? 'User'}',
        'photo': '${u['photoUrl'] ?? ''}',
        'country': '${u['country'] ?? ''}',
        'text': t,
        'images': _images,
        'likes': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _say(context, 'Post failed: $e');
      }
    }
  }

  Widget _tool(IconData icon, VoidCallback onTap) => IconButton(
      iconSize: 34, color: _green, icon: Icon(icon), onPressed: onTap);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _bg,
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom),
            child: Container(
              height: 66,
              decoration: const BoxDecoration(
                color: Color(0xFFE2FBC4),
                border: Border(top: BorderSide(color: _bright)),
              ),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _tool(Icons.tag, () => _insert('#')),
                    _tool(Icons.sentiment_satisfied_alt, _emoji),
                    _tool(Icons.alternate_email, () => _insert('@')),
                    _tool(Icons.image_outlined, _pick),
                  ]),
            ),
          ),
        ),
        body: SafeArea(
          child: Stack(children: [
            ..._leaves(true),
            ..._leaves(false),
            ListView(padding: const EdgeInsets.all(14), children: [
              Row(children: [
                const BackButton(color: _green),
                const Expanded(
                  child: Text('Create post',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: _green,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFC6FB84),
                      foregroundColor: _green),
                  onPressed: _busy ? null : _post,
                  child: Text(_busy ? '...' : 'Post'),
                ),
              ]),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFF6CC24A)),
                ),
                child: Column(children: [
                  TextField(
                    controller: _text,
                    maxLength: 1000,
                    minLines: 9,
                    maxLines: null,
                    style: const TextStyle(color: Colors.black87),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Let’s share your story together!',
                      hintStyle: TextStyle(color: Colors.black54),
                      counterStyle: TextStyle(color: _green),
                    ),
                  ),
                  if (_images.isNotEmpty)
                    Wrap(spacing: 8, children: [
                      for (var i = 0; i < _images.length; i++)
                        GestureDetector(
                          onTap: () => setState(() => _images.removeAt(i)),
                          child: Stack(children: [
                            Image.memory(_bytes(_images[i]),
                                width: 80, height: 80, fit: BoxFit.cover),
                            const Icon(Icons.cancel, color: Colors.white),
                          ]),
                        ),
                    ]),
                  const SizedBox(height: 12),
                  ListTile(
                    tileColor: const Color(0xFFEAFDD6),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    leading: const Icon(Icons.add_photo_alternate_outlined,
                        color: _green, size: 34),
                    title: const Text('Add photos',
                        style: TextStyle(color: _green)),
                    trailing: const Icon(Icons.add, color: _green),
                    onTap: _pick,
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  backgroundColor: _soft,
                  shape: const StadiumBorder(),
                  label: const Text('# App Topic',
                      style: TextStyle(
                          color: _green, fontWeight: FontWeight.w800)),
                  onPressed: () => _insert('#AppTopic '),
                ),
              ),
            ]),
          ]),
        ),
      );
}
