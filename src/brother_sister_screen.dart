import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'user_id.dart';

// users/{uid}/bonds/{brother1..sister3}      -> {uid, at}
// users/{uid}/bondRequests/{bhejne wala_kind} -> {from, kind, slot, at}

const _gold = Color(0xFFE8C36A);

CollectionReference<Map<String, dynamic>> _col(String uid, String name) =>
    FirebaseFirestore.instance.collection('users').doc(uid).collection(name);

class BrotherSisterScreen extends StatefulWidget {
  const BrotherSisterScreen({super.key});
  @override
  State<BrotherSisterScreen> createState() => _BrotherSisterScreenState();
}

class _BrotherSisterScreenState extends State<BrotherSisterScreen> {
  final _me = FirebaseAuth.instance.currentUser!.uid;
  late final _bonds = _col(_me, 'bonds').snapshots();
  late final _requests = _col(_me, 'bondRequests').snapshots();
  String _kind = 'brother';
  int _slot = 1;
  bool _busy = false;

  String get _label => _kind == 'brother' ? 'Brother' : 'Sister';
  Color get _main =>
      _kind == 'brother' ? const Color(0xFF0B4DB8) : const Color(0xFFB01E62);
  Color get _dark =>
      _kind == 'brother' ? const Color(0xFF040A24) : const Color(0xFF26040F);

  void _say(String m) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    }
  }

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    _busy = true;
    try {
      await job();
    } catch (e) {
      _say('Failed: $e');
    }
    _busy = false;
  }

  /// Profile ke Relationship tab ke liye. Ijazat na ho to chup rehta hai.
  Future<void> _mirror(String uid, String kind) async {
    try {
      final all = await _col(uid, 'bonds').get();
      final mine = all.docs.where((d) => d.id.startsWith(kind));
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        '${kind}Uid': mine.isEmpty ? '' : '${mine.first.data()['uid']}',
      });
    } catch (_) {}
  }

  Future<void> _bind() async {
    final kind = _kind, slot = _slot, label = _label;
    final ctrl = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Bind $label'),
        content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'User ID')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, ctrl.text.trim()),
              child: const Text('Send')),
        ],
      ),
    );
    if (text == null || text.isEmpty) return;
    await _run(() async {
      final users = FirebaseFirestore.instance.collection('users');
      var q = await users
          .where('displayId', isEqualTo: idValue(text))
          .limit(1)
          .get();
      if (q.docs.isEmpty) {
        q = await users.where('displayId', isEqualTo: text).limit(1).get();
      }
      if (q.docs.isEmpty) return _say('User not found');
      final other = q.docs.first.id;
      if (other == _me) return _say('This is your own ID');
      final mine = await _col(_me, 'bonds').get();
      if (mine.docs.any((d) => d.data()['uid'] == other)) {
        return _say('Already bound');
      }
      await _col(other, 'bondRequests').doc('${_me}_$kind').set({
        'from': _me,
        'kind': kind,
        'slot': slot,
        'at': FieldValue.serverTimestamp(),
      });
      _say('Request sent');
    });
  }

  Future<String?> _freeSlot(String uid, String kind, int wanted) async {
    final used = (await _col(uid, 'bonds').get()).docs.map((d) => d.id).toSet();
    for (final n in [wanted, 1, 2, 3]) {
      if (!used.contains('$kind$n')) return '$kind$n';
    }
    return null;
  }

  Future<void> _accept(QueryDocumentSnapshot<Map<String, dynamic>> r) =>
      _run(() async {
        final from = '${r.data()['from']}', kind = '${r.data()['kind']}';
        final wanted = (r.data()['slot'] as num?)?.toInt() ?? 1;
        final have = await _col(_me, 'bonds').get();
        if (have.docs.any((d) => d.data()['uid'] == from)) {
          await r.reference.delete();
          return _say('Already bound');
        }
        final mine = await _freeSlot(_me, kind, wanted);
        final theirs = await _freeSlot(from, kind, wanted);
        if (mine == null || theirs == null) return _say('All 3 places are full');
        final at = FieldValue.serverTimestamp();
        final batch = FirebaseFirestore.instance.batch();
        batch.set(_col(_me, 'bonds').doc(mine), {'uid': from, 'at': at});
        batch.set(_col(from, 'bonds').doc(theirs), {'uid': _me, 'at': at});
        batch.delete(r.reference);
        await batch.commit();
        await _mirror(_me, kind);
        await _mirror(from, kind);
      });

  Future<void> _unbind(String other) async {
    final kind = _kind, id = '$_kind$_slot';
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Remove this $_label?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Remove')),
        ],
      ),
    );
    if (yes != true) return;
    await _run(() async {
      final theirs =
          await _col(other, 'bonds').where('uid', isEqualTo: _me).get();
      final batch = FirebaseFirestore.instance.batch();
      batch.delete(_col(_me, 'bonds').doc(id));
      for (final d in theirs.docs) {
        if (d.id.startsWith(kind)) batch.delete(d.reference);
      }
      await batch.commit();
      await _mirror(_me, kind);
      await _mirror(other, kind);
    });
  }

  Widget _person(String? uid, Widget Function(String name, String photo) child) =>
      FutureBuilder(
        key: ValueKey(uid),
        future: uid == null
            ? null
            : FirebaseFirestore.instance.collection('users').doc(uid).get(),
        builder: (_, s) {
          final d = s.data?.data() ?? {};
          return child('${d['name'] ?? ''}', '${d['photoUrl'] ?? ''}');
        },
      );

  Widget _dp(String? uid) => _person(
      uid,
      (name, photo) => CircleAvatar(
            backgroundColor: const Color(0xFF7B1FA2),
            backgroundImage: photo.isEmpty ? null : NetworkImage(photo),
            child: photo.isNotEmpty
                ? null
                : Text(name.isEmpty ? '' : name[0].toUpperCase(),
                    style: const TextStyle(fontSize: 26, color: Colors.white)),
          ));

  Widget _pill(String text, bool on, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 46,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: on
                    ? [_main, _dark, _main]
                    : const [Color(0xFF3A3A3A), Color(0xFF111111)]),
            border: Border.all(color: on ? _gold : Colors.white38, width: 1.5),
          ),
          child: Text(text,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800)),
        ),
      );

  /// Video se kati hui tasveer (chaurai 720). [over] usi ke pixel hisab se.
  Widget _art(String file, double height, List<(Rect, Widget)> over) =>
      LayoutBuilder(builder: (_, box) {
        final s = box.maxWidth / 720;
        return SizedBox(
          height: height * s,
          child: Stack(children: [
            Positioned.fill(child: Image.asset(file, fit: BoxFit.fill)),
            for (final (r, w) in over)
              Positioned(
                  left: r.left * s,
                  top: r.top * s,
                  width: r.width * s,
                  height: r.height * s,
                  child: w),
          ]),
        );
      });

  Widget _tap(VoidCallback onTap) =>
      GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap);

  void _pick(String kind) => setState(() {
        _kind = kind;
        _slot = 1;
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _dark,
        body: SafeArea(
          child: StreamBuilder(
            stream: _bonds,
            builder: (context, snap) {
              String? other;
              for (final d in snap.data?.docs ?? []) {
                if (d.id == '$_kind$_slot') other = '${d.data()['uid']}';
              }
              return ListView(padding: EdgeInsets.zero, children: [
                _art('bs_header.png', 805, [
                  (
                    const Rect.fromLTWH(20, 20, 100, 100),
                    _tap(() => Navigator.pop(context))
                  ),
                ]),
                _art('bs_tab_$_kind.png', 110, [
                  (
                    const Rect.fromLTWH(0, 0, 360, 110),
                    _tap(() => _pick('brother'))
                  ),
                  (
                    const Rect.fromLTWH(360, 0, 360, 110),
                    _tap(() => _pick('sister'))
                  ),
                ]),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  child: Row(children: [
                    for (var n = 1; n <= 3; n++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: _pill('$_label $n', _slot == n,
                              () => setState(() => _slot = n)),
                        ),
                      ),
                  ]),
                ),
                _art('bs_${_kind}_bind.png', 340, [
                  (const Rect.fromLTWH(87, 68, 132, 132), _dp(_me)),
                  if (other != null)
                    (const Rect.fromLTWH(501, 68, 132, 132), _dp(other)),
                  (
                    const Rect.fromLTWH(175, 232, 370, 80),
                    other == null
                        ? _tap(_bind)
                        : _pill('Unbind', true, () => _unbind(other!))
                  ),
                ]),
                StreamBuilder(
                  stream: _requests,
                  builder: (_, s) => Column(children: [
                    for (final r in s.data?.docs ?? [])
                      _person(
                          '${r.data()['from']}',
                          (name, _) => Card(
                                child: ListTile(
                                  title: Text(name),
                                  subtitle: Text(
                                      'Wants to be your ${r.data()['kind']}'),
                                  trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                            icon: const Icon(Icons.close),
                                            onPressed: () => _run(
                                                () => r.reference.delete())),
                                        IconButton(
                                            icon: const Icon(Icons.check),
                                            onPressed: () => _accept(r)),
                                      ]),
                                ),
                              )),
                  ]),
                ),
                for (final m in const ['1m', '10m'])
                  _art('bs_${_kind}_$m.png', m == '1m' ? (_kind == 'brother' ? 394 : 391) : (_kind == 'brother' ? 396 : 397), [
                    (
                      const Rect.fromLTWH(180, 285, 360, 85),
                      _tap(() => _say('Rewards coming soon'))
                    ),
                  ]),
              ]);
            },
          ),
        ),
      );
}
