import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

// رینک 'users' کلیکشن کے اس فیلڈ کے حساب سے بنے گا۔
// اپنی ایپ میں جو فیلڈ استعمال ہوتا ہے (مثلاً coins, totalGifts) وہ یہاں لکھ دیں۔
const String kRankField = 'coins';

const Color _gold = Color(0xFFFFB82E);
const Color _goldLight = Color(0xFFFFE27A);
const Color _deepPurple = Color(0xFF3B1480);

String _s(dynamic v) => (v ?? '').toString().trim();

String _userName(Map<String, dynamic> m) {
  final n = _s(m['name']).isNotEmpty ? _s(m['name']) : _s(m['displayName']);
  return n.isEmpty ? 'User' : n;
}

String _userPhoto(Map<String, dynamic> m) =>
    _s(m['photoUrl']).isNotEmpty ? _s(m['photoUrl']) : _s(m['photoURL']);

// ---------------------------------------------------------------------------
// مشترکہ ڈھانچہ
// ---------------------------------------------------------------------------
class _Page extends StatelessWidget {
  final String title;
  final Widget body;
  final Widget? fab;

  const _Page({required this.title, required this.body, this.fab});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF12062E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A1A9A),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: _goldLight,
          ),
        ),
      ),
      floatingActionButton: fab,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4A1A9A), Color(0xFF1E0B4A), Color(0xFF12062E)],
          ),
        ),
        child: body,
      ),
    );
  }
}

Widget _list(
  AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snap,
  String emptyText,
  Widget Function(QueryDocumentSnapshot<Map<String, dynamic>> d, int i) item,
) {
  if (snap.hasError) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text('Error: ${snap.error}',
            style: const TextStyle(color: Colors.white70)),
      ),
    );
  }
  if (!snap.hasData) {
    return const Center(child: CircularProgressIndicator());
  }
  final docs = snap.data!.docs;
  if (docs.isEmpty) {
    return Center(
      child: Text(emptyText, style: const TextStyle(color: Colors.white70)),
    );
  }
  return ListView.separated(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
    itemCount: docs.length,
    separatorBuilder: (_, __) => const SizedBox(height: 10),
    itemBuilder: (context, i) => item(docs[i], i),
  );
}

BoxDecoration _cardBox(List<Color> colors) => BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
      border: Border.all(color: const Color(0x66FFD23F)),
    );

class _Avatar extends StatelessWidget {
  final String url;
  final String name;
  final double radius;

  const _Avatar({required this.url, required this.name, this.radius = 24});

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0x44FFFFFF),
      backgroundImage: url.isEmpty ? null : NetworkImage(url),
      child: url.isEmpty
          ? Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            )
          : null,
    );
  }
}

// ---------------------------------------------------------------------------
// FAMILY
// ---------------------------------------------------------------------------
class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  Future<void> _createFamily(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final col = FirebaseFirestore.instance.collection('families');
    final messenger = ScaffoldMessenger.of(context);

    try {
      final mine = await col.where('ownerId', isEqualTo: user.uid).limit(1).get();
      if (mine.docs.isNotEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('You already have a family')),
        );
        return;
      }
      if (!context.mounted) return;

      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Create Family'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Family name'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Create'),
            ),
          ],
        ),
      );
      final name = ctrl.text.trim();
      if (ok != true || name.isEmpty) return;

      await col.doc(user.uid).set({
        'name': name,
        'ownerId': user.uid,
        'ownerName': user.displayName ?? 'Owner',
        'members': 1,
        'memberIds': [user.uid],
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _join(BuildContext context, String familyId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await FirebaseFirestore.instance
          .collection('families')
          .doc(familyId)
          .update({
        'memberIds': FieldValue.arrayUnion([user.uid]),
        'members': FieldValue.increment(1),
      });
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return _Page(
      title: 'Family',
      fab: FloatingActionButton.extended(
        backgroundColor: _gold,
        foregroundColor: _deepPurple,
        onPressed: () => _createFamily(context),
        icon: const Icon(Icons.add),
        label: const Text('Create Family'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('families')
            .orderBy('createdAt', descending: true)
            .limit(50)
            .snapshots(),
        builder: (context, snap) => _list(
          snap,
          'No family yet. Create the first one!',
          (d, i) {
            final m = d.data();
            final members = (m['members'] as num?)?.toInt() ?? 1;
            final ids = List<String>.from((m['memberIds'] as List?) ?? const []);
            final joined = ids.contains(uid);
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: _cardBox(
                  const [Color(0xFF8E44FF), Color(0xFF3B1480)]),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 26,
                    backgroundColor: Color(0x33FFFFFF),
                    child: Icon(Icons.groups_rounded,
                        color: _goldLight, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _s(m['name']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Owner: ${_s(m['ownerName'])}  •  $members members',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  joined
                      ? const Icon(Icons.check_circle_rounded,
                          color: _goldLight)
                      : FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _gold,
                            foregroundColor: _deepPurple,
                          ),
                          onPressed: () => _join(context, d.id),
                          child: const Text('Join'),
                        ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// RANK
// ---------------------------------------------------------------------------
class RankScreen extends StatelessWidget {
  const RankScreen({super.key});

  static const List<Color> _medal = [
    Color(0xFFFFD23F),
    Color(0xFFCFD8DC),
    Color(0xFFCD7F32),
  ];

  @override
  Widget build(BuildContext context) {
    return _Page(
      title: 'Rank',
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .orderBy(kRankField, descending: true)
            .limit(50)
            .snapshots(),
        builder: (context, snap) => _list(
          snap,
          'No ranking yet.',
          (d, i) {
            final m = d.data();
            final name = _userName(m);
            final value = (m[kRankField] as num?)?.toInt() ?? 0;
            final top = i < 3;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: _cardBox(top
                  ? const [Color(0xFF6A2BD0), Color(0xFF2A0E66)]
                  : const [Color(0xFF3A1A80), Color(0xFF1E0B4A)]),
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    child: top
                        ? Icon(Icons.emoji_events_rounded,
                            color: _medal[i], size: 30)
                        : Text(
                            '${i + 1}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                  ),
                  const SizedBox(width: 8),
                  _Avatar(url: _userPhoto(m), name: name),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const Icon(Icons.monetization_on_rounded,
                      color: _goldLight, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    '$value',
                    style: const TextStyle(
                      color: _goldLight,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CP
// ---------------------------------------------------------------------------
class CpScreen extends StatelessWidget {
  const CpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _Page(
      title: 'CP',
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('cp')
            .orderBy('createdAt', descending: true)
            .limit(50)
            .snapshots(),
        builder: (context, snap) => _list(
          snap,
          'No CP yet.',
          (d, i) {
            final m = d.data();
            final n1 = _s(m['user1Name']);
            final n2 = _s(m['user2Name']);
            return Container(
              padding: const EdgeInsets.all(14),
              decoration:
                  _cardBox(const [Color(0xFFD81B60), Color(0xFF5A0A2A)]),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _Avatar(
                            url: _s(m['user1Photo']),
                            name: n1,
                            radius: 28),
                        const SizedBox(height: 6),
                        Text(
                          n1.isEmpty ? 'User' : n1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.favorite_rounded,
                      color: _goldLight, size: 34),
                  Expanded(
                    child: Column(
                      children: [
                        _Avatar(
                            url: _s(m['user2Photo']),
                            name: n2,
                            radius: 28),
                        const SizedBox(height: 6),
                        Text(
                          n2.isEmpty ? 'User' : n2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
