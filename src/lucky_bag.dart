// Lucky Bag: بھیجنے والی شیٹ، اور چیٹ میں بیگ کھولنے والا کارڈ۔
// بیگ روم کے messages میں type 'luckybag' کے طور پر محفوظ ہوتا ہے۔
import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'level_service.dart';

const _ink = Color(0xFF45294F);
const _border = Color(0xFFE5A862);
const _sel = [Color(0xFFE8A25E), Color(0xFFFB3C86)];

Future<void> showLuckyBag(
  BuildContext context,
  DocumentReference<Map<String, dynamic>> room,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _LuckyBagSheet(room: room),
  );
}

class _LuckyBagSheet extends StatefulWidget {
  final DocumentReference<Map<String, dynamic>> room;
  const _LuckyBagSheet({required this.room});

  @override
  State<_LuckyBagSheet> createState() => _LuckyBagSheetState();
}

class _LuckyBagSheetState extends State<_LuckyBagSheet> {
  int _coins = 10000;
  int _number = 10;
  int _minutes = 0;
  bool _busy = false;
  String? _error;

  Future<void> _send() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final db = FirebaseFirestore.instance;
    final user = FirebaseAuth.instance.currentUser!;
    final me = db.collection('users').doc(user.uid);
    final bag = widget.room.collection('messages').doc();
    try {
      // سکے کٹنا اور بیگ بننا ایک ساتھ ہوتا ہے
      await db.runTransaction((tx) async {
        final snap = await tx.get(me);
        final have = ((snap.data()?['coins'] ?? 0) as num).toInt();
        if (have < _coins) throw 'Not enough coins';
        tx.update(me, {
          'coins': have - _coins,
          'lastBagRoom': widget.room.id,
          'lastBagId': bag.id,
        });
        tx.set(bag, {
          'type': 'luckybag',
          'uid': user.uid,
          'name': user.displayName ?? 'User',
          'text': '🧧 sent a Lucky Bag ($_coins coins)',
          'coins': _coins,
          'number': _number,
          'minutes': _minutes,
          'left': _coins,
          'claimed': <String, int>{},
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
      await addExp(user.uid, 0, _coins);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$e';
        });
      }
    }
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text('✦ $text ✦',
            style: const TextStyle(
                color: _ink, fontSize: 16, fontWeight: FontWeight.w700)),
      );

  Widget _options(List<int> values, int current, ValueChanged<int> onPick) {
    return Row(
      children: [
        for (final v in values)
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => onPick(v)),
              child: Container(
                height: 40,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: v == current
                      ? const LinearGradient(colors: _sel)
                      : null,
                  border: v == current ? null : Border.all(color: _border),
                ),
                child: Text('$v',
                    style: TextStyle(
                        color: v == current ? Colors.white : _ink,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 20, 14, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Lucky Bag', style: TextStyle(color: _ink, fontSize: 16)),
            _title('Coins'),
            _options([10000, 50000, 100000, 500000], _coins, (v) => _coins = v),
            _title('Number'),
            _options([10, 20, 40, 60], _number, (v) => _number = v),
            _title('Countdown minutes'),
            _options([0, 1, 3, 5], _minutes, (v) => _minutes = v),
            const SizedBox(height: 20),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            GestureDetector(
              onTap: _send,
              child: Container(
                height: 50,
                width: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(25),
                  gradient: const LinearGradient(
                      colors: [Color(0xFFEF66A0), Color(0xFFEB9140)]),
                ),
                child: Text(_busy ? 'Sending...' : 'Send',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// چیٹ میں نظر آنے والا بیگ
class LuckyBagCard extends StatefulWidget {
  final DocumentReference<Map<String, dynamic>> bag;
  final Map<String, dynamic> data;
  const LuckyBagCard({super.key, required this.bag, required this.data});

  @override
  State<LuckyBagCard> createState() => _LuckyBagCardState();
}

class _LuckyBagCardState extends State<LuckyBagCard> {
  Timer? _timer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _wait > 0) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// کھلنے میں باقی سیکنڈ
  int get _wait {
    final at = widget.data['createdAt'] as Timestamp?;
    final minutes = ((widget.data['minutes'] ?? 0) as num).toInt();
    if (minutes == 0) return 0;
    if (at == null) return minutes * 60;
    final left = at
        .toDate()
        .add(Duration(minutes: minutes))
        .difference(DateTime.now())
        .inSeconds;
    return left < 0 ? 0 : left;
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _open() async {
    if (_busy) return;
    _busy = true;
    final db = FirebaseFirestore.instance;
    final uid = FirebaseAuth.instance.currentUser!.uid;
    try {
      final won = await db.runTransaction<int>((tx) async {
        final data = (await tx.get(widget.bag)).data();
        if (data == null) throw 'Lucky Bag not found';
        final claimed = (data['claimed'] ?? const {}) as Map;
        if (claimed.containsKey(uid)) throw 'You already opened this bag';
        final left = ((data['left'] ?? 0) as num).toInt();
        final people = (data['number'] as num).toInt() - claimed.length;
        if (people <= 0 || left <= 0) throw 'Lucky Bag is empty';
        // آخری شخص کو باقی سب، دوسروں کو اندازاً برابر (قسمت کے مطابق)
        var share = people == 1 ? left : 1 + Random().nextInt(2 * left ~/ people);
        share = min(share, left - (people - 1));
        tx.update(widget.bag, {'left': left - share, 'claimed.$uid': share});
        tx.update(db.collection('users').doc(uid),
            {
          'coins': FieldValue.increment(share),
          'lastBagRoom': widget.bag.parent.parent!.id,
          'lastBagId': widget.bag.id,
        });
        return share;
      }, maxAttempts: 10);
      _say('You got $won coins');
    } catch (e) {
      _say('$e');
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final claimed = (widget.data['claimed'] ?? const {}) as Map;
    final number = ((widget.data['number'] ?? 0) as num).toInt();
    final wait = _wait;
    final mine = claimed[uid];
    final done = mine != null || claimed.length >= number;
    final button = mine != null
        ? 'Got $mine'
        : done
            ? 'Empty'
            : wait > 0
                ? '${wait ~/ 60}:${(wait % 60).toString().padLeft(2, '0')}'
                : 'Open';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: const LinearGradient(colors: _sel),
      ),
      child: Row(
        children: [
          Image.asset('rt_luckybag.png',
              width: 40,
              height: 40,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.redeem, color: Colors.white)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${widget.data['name']}: Lucky Bag\n'
              '${widget.data['coins']} coins • ${claimed.length}/$number',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
          ElevatedButton(
            onPressed: done || wait > 0 ? null : _open,
            child: Text(button),
          ),
        ],
      ),
    );
  }
}
