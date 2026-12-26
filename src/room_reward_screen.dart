import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'leaderboard.dart';

/// Room contribution (M = 10 لاکھ)۔ ریوارڈ ہمیشہ 10%: 3M -> 300K
const _tiers = [
  3, 6, 10, 14, 20, 30, 40, 50, 60, 70, 80, 90, 100, 120, 160, 200, 240, //
  300, 360, 400, 600, 800, 1000, 1200, 1400, 1600, 1800, 2000
];

int roomReward(int sent) {
  var r = 0;
  for (final t in _tiers) {
    if (sent >= t * 1000000) r = t * 100000;
  }
  return r;
}

String _short(int v) {
  String f(double x) => x.toStringAsFixed(1).replaceAll('.0', '');
  if (v >= 1000000) return '${f(v / 1000000)}M';
  if (v >= 1000) return '${f(v / 1000)}K';
  return '$v';
}

/// پچھلے ہفتے جن کا ریوارڈ ابھی نہیں لیا گیا
Map<String, int> _unclaimed(Map<String, dynamic> p) {
  final done = (p['claimed'] ?? const []) as List;
  final now = periodKeys()[1];
  return {
    for (final e in ((p['week'] ?? const {}) as Map).entries)
      if (e.key != now && !done.contains(e.key))
        if (roomReward((e.value as num).toInt()) > 0)
          '${e.key}': roomReward((e.value as num).toInt()),
  };
}

class RoomRewardScreen extends StatefulWidget {
  final String hostId;
  const RoomRewardScreen({super.key, required this.hostId});
  @override
  State<RoomRewardScreen> createState() => _RoomRewardScreenState();
}

class _RoomRewardScreenState extends State<RoomRewardScreen> {
  late final _ref = FirebaseFirestore.instance
      .collection('room_profiles')
      .doc(widget.hostId);
  late var _stream = _ref.snapshots();
  bool _busy = false;

  Future<void> _claim() async {
    if (_busy) return;
    setState(() => _busy = true);
    final db = FirebaseFirestore.instance;
    final user = db.collection('users').doc(widget.hostId);
    var msg = 'Claim failed, try again';
    try {
      var got = 0;
      await db.runTransaction((tx) async {
        final open = _unclaimed((await tx.get(_ref)).data() ?? {});
        got = open.values.fold(0, (a, b) => a + b);
        if (got == 0) return;
        tx.set(user, {'coins': FieldValue.increment(got)},
            SetOptions(merge: true));
        tx.set(user.collection('coin_records').doc(), {
          'amount': got,
          'note': 'Room Reward',
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.set(
            _ref,
            {
              'claimed': FieldValue.arrayUnion(open.keys.toList()),
              'rewardTotal': FieldValue.increment(got),
            },
            SetOptions(merge: true));
      });
      msg = '${_short(got)} coins added to your wallet';
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _rules() => showDialog(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFF0B2038),
          title: const Text('Rules',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF9FF5EC))),
          content: const SingleChildScrollView(
            child: Text(
              '1. Gifts sent in the room count as room contribution. The room '
              'gets 10% of the highest tier reached as a coin reward.\n\n'
              '2. The week ends every Monday at 05:00 (Pakistan time).\n\n'
              '3. After the week ends, the room owner can claim the reward. '
              'Coins go directly to the owner\'s wallet.\n\n'
              '4. This event is not related to Apple or Google.\n\n'
              '5. If the first tier (3M) is not reached, there is no reward. '
              'Unclaimed rewards are accumulated.',
              style: TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c), child: const Text('OK')),
          ],
        ),
      );

  // تصویر 720 چوڑی ہے، ناپ اسی حساب سے
  Widget _value(double top, String text) => Positioned(
        right: 86,
        top: top,
        height: 36,
        child: Center(
          child: Text(text,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w700)),
        ),
      );

  Widget _cell(String text, Color color) => Expanded(
        child: Center(
          child: Text(text,
              style: TextStyle(
                  color: color, fontSize: 14, fontWeight: FontWeight.w700)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final owner = FirebaseAuth.instance.currentUser?.uid == widget.hostId;
    return Scaffold(
      backgroundColor: const Color(0xFF06182F),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFD3B5),
        foregroundColor: const Color(0xFF201A18),
        centerTitle: true,
        title: const Text('Room Reward Event',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => setState(() => _stream = _ref.snapshots())),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, s) {
          final p = s.data?.data() ?? <String, dynamic>{};
          final week =
              (((p['week'] as Map?)?[periodKeys()[1]] ?? 0) as num).toInt();
          final open = _unclaimed(p).values.fold(0, (a, b) => a + b);
          final total = ((p['rewardTotal'] ?? 0) as num).toInt();
          return ListView(children: [
            FittedBox(
              child: SizedBox(
                width: 720,
                height: 1268,
                child: Stack(children: [
                  Positioned.fill(
                      child: Image.asset('reward_bg.png', fit: BoxFit.fill)),
                  Positioned(
                    left: 572,
                    top: 168,
                    width: 112,
                    height: 52,
                    child: GestureDetector(
                        behavior: HitTestBehavior.opaque, onTap: _rules),
                  ),
                  _value(678, _short(total)),
                  _value(830, _short(open)),
                  _value(968, _short(week)),
                ]),
              ),
            ),
            if (owner && open > 0)
              Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: _busy ? null : _claim,
                  child: Text('Claim ${_short(open)} coins'),
                ),
              ),
            Container(
              margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              color: Colors.black87,
              child: Column(children: [
                for (final t in _tiers)
                  Container(
                    height: 28,
                    decoration: const BoxDecoration(
                        border: Border(
                            bottom: BorderSide(color: Color(0xFFB8860B)))),
                    child: Row(children: [
                      _cell('${t}M', Colors.white),
                      _cell('${_short(t * 100000)} 🪙', const Color(0xFFFFD54A)),
                    ]),
                  ),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}
