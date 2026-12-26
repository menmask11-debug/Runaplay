import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'level_service.dart';

import 'profile_screen.dart'; // VipTier, TierBanner, kVipDays وغیرہ یہیں سے آتے ہیں

const _vipNames = [
  'Novice Voyager', 'Silver Knight', 'Jade Guardian', 'Frost Warden',
  'Golden Sentinel', 'Crimson Lord', 'Amethyst Regent', 'Sapphire Sovereign',
  'Phoenix Emperor', 'Astral Crownkeeper',
];

const _svipNames = [
  'Rising Noble', 'Rose Duchess', 'Jade Archduke', 'Frost Prince',
  'Golden Monarch', 'Ruby Sovereign', 'Violet Emperor', 'Azure Overlord',
  'Solar Phoenix', 'Celestial Throne',
];

// ہر لیول کا daily reward (index 0 = لیول 1) — ویڈیو کے مطابق
const _vipDaily = <int>[
  1100000, 2100000, 3120000, 4120000, 6120000,
  8080000, 10100000, 13130000, 16160000, 20200000,
];

const _svipDaily = <int>[
  250000, 500000, 900000, 1500000, 2500000,
  4000000, 6500000, 10000000, 15000000, 20000000,
];

String _fmtNum(int n) => n.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'),
      (m) => '${m[1]},',
    );

// نوٹ: ایپ میں ابھی صرف Badge, Frame اور Profile Card کام کرتے ہیں۔
// باقی Privileges فی الحال صرف ڈیزائن میں دکھتی ہیں۔
const _vipPerks = <(IconData, String)>[
  (Icons.monetization_on, 'Daily Reward'),
  (Icons.shield, 'Badge'),
  (Icons.crop_square, 'Frame'),
  (Icons.text_fields, 'Colored Username'),
  (Icons.badge, 'Profile Card Style'),
  (Icons.login, 'Entry'),
  (Icons.chat_bubble_outline, 'Chat Bubble'),
];

const _svipPerks = <(IconData, String)>[
  (Icons.monetization_on, 'Daily Reward'),
  (Icons.meeting_room, 'Special Room Welcome'),
  (Icons.military_tech, 'Special Medal'),
  (Icons.stars, 'Special Icon'),
  (Icons.filter_frames, 'Exclusive Frame'),
  (Icons.rocket_launch, 'Exclusive Mounts'),
  (Icons.auto_awesome, 'Personal Decoration'),
  (Icons.crop_portrait, 'Room Frame'),
  (Icons.photo_album, 'Photo Album Decoration'),
  (Icons.event_seat, 'Special Seat'),
];

int _lvl(int l) => l < 1 ? 1 : (l > 10 ? 10 : l);

class _HexClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(s.width * .5, 0)
    ..lineTo(s.width, s.height * .2)
    ..lineTo(s.width, s.height * .7)
    ..lineTo(s.width * .5, s.height)
    ..lineTo(0, s.height * .7)
    ..lineTo(0, s.height * .2)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> old) => false;
}

class VipCenterScreen extends StatefulWidget {
  final bool svip;
  const VipCenterScreen({super.key, required this.svip});

  @override
  State<VipCenterScreen> createState() => _VipCenterScreenState();
}

class _VipCenterScreenState extends State<VipCenterScreen> {
  bool _busy = false;
  bool _init = false;
  int _sel = 1;

  String get _name => widget.svip ? 'SVIP' : 'VIP';
  String get _untilField => widget.svip ? 'svipUntil' : 'vipUntil';
  String get _levelField => widget.svip ? 'svipLevel' : 'vipLevel';
  int _price(int l) =>
      widget.svip ? kSvipBasePrice * l : kVipPrices[_lvl(l) - 1];

  String _fmt(DateTime t) =>
      '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';

  // خریداری کا لاجک بالکل پرانا ہی ہے
  Future<void> _buy(int sel) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final price = _price(sel);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Buy $_name$sel'),
        content: Text('${_fmtNum(price)} coins for $kVipDays days. Continue?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Buy')),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    final ref = FirebaseFirestore.instance.collection('users').doc(uid);
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(ref);
        final data = snap.data() ?? {};
        final coins = ((data['coins'] ?? 0) as num).toInt();
        if (coins < price) throw Exception('Not enough coins');

        final now = DateTime.now();
        final old = data[_untilField];
        final oldActive = old is Timestamp && old.toDate().isAfter(now);
        final storedLevel = ((data[_levelField] ?? 0) as num).toInt();
        final curLevel = oldActive ? _lvl(storedLevel) : 0;
        if (sel < curLevel) throw Exception('Higher level active');

        var base = now;
        if (sel == curLevel && oldActive) base = old.toDate();
        final until = base.add(const Duration(days: kVipDays));

        tx.update(ref, {
          'coins': FieldValue.increment(-price),
          _untilField: Timestamp.fromDate(until),
          _levelField: sel,
        });
        tx.set(ref.collection('coin_records').doc(), {
          'amount': -price,
          'note': '$_name$sel $kVipDays days',
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
      await addExp(ref.id, 0, price);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$_name$sel activated!')),
        );
      }
    } catch (e) {
      if (mounted) {
        final s = e.toString();
        final msg = s.contains('Not enough coins')
            ? 'Not enough coins'
            : s.contains('Higher level active')
                ? 'You already have a higher level'
                : 'Purchase failed. Try again.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _hexBadge(VipTier tier) {
    return ClipPath(
      clipper: _HexClipper(),
      child: Container(
        width: 150,
        height: 165,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [tier.accent, tier.mid, tier.dark],
          ),
        ),
        child: Text(tier.label,
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              shadows: [Shadow(blurRadius: 4, color: Colors.black)],
            )),
      ),
    );
  }

  Widget _perkTile(VipTier tier, (IconData, String) p) {
    final isDaily = p.$2 == 'Daily Reward';
    final amount = widget.svip ? _svipDaily[_sel - 1] : _vipDaily[_sel - 1];
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(.35),
        border: Border.all(color: tier.accent, width: 1.6),
        borderRadius: widget.svip
            ? const BorderRadius.vertical(
                top: Radius.circular(40), bottom: Radius.circular(12))
            : BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(p.$1, color: tier.accent, size: 34),
          const SizedBox(height: 6),
          Text(p.$2,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 12)),
          if (isDaily)
            Text('${_fmtNum(amount)}/Day',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: tier.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final perks = widget.svip ? _svipPerks : _vipPerks;
    final names = widget.svip ? _svipNames : _vipNames;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: const Color(0xFF070B1E),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: Colors.white,
        title: Text('$_name Center',
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: uid == null
          ? const Center(
              child: Text('Please login',
                  style: TextStyle(color: Colors.white70)))
          : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .snapshots(),
              builder: (context, snap) {
                final d = snap.data?.data() ?? {};
                final coins = ((d['coins'] ?? 0) as num).toInt();
                final v = d[_untilField];
                final until = v is Timestamp ? v.toDate() : null;
                final active = until != null && until.isAfter(DateTime.now());
                final stored = ((d[_levelField] ?? 0) as num).toInt();
                final cur = active ? _lvl(stored) : 0;

                if (!_init) {
                  _sel = cur > 0 ? cur : 1;
                  _init = true;
                }

                final tier = VipTier(_sel, widget.svip);
                final price = _price(_sel);

                String btn;
                VoidCallback? onTap;
                if (_sel < cur) {
                  btn = 'You have a higher level';
                  onTap = null;
                } else if (_sel == cur) {
                  btn = 'Extend $kVipDays days  ·  ${_fmtNum(price)} coins';
                  onTap = () => _buy(_sel);
                } else {
                  btn = widget.svip
                      ? 'Get $_name$_sel  ·  ${_fmtNum(price)} coins'
                      : 'Buy $_name$_sel  ·  ${_fmtNum(price)} coins';
                  onTap = () => _buy(_sel);
                }
                final canTap = onTap != null && !_busy;

                return Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [tier.dark, const Color(0xFF070B1E)],
                    ),
                  ),
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.only(top: kToolbarHeight),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 48,
                            child: ListView.separated(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              scrollDirection: Axis.horizontal,
                              itemCount: 10,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, i) {
                                final lv = i + 1;
                                final t = VipTier(lv, widget.svip);
                                final sel = lv == _sel;
                                return GestureDetector(
                                  onTap: () => setState(() => _sel = lv),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(22),
                                      gradient: sel
                                          ? LinearGradient(
                                              colors: [t.accent, t.mid])
                                          : null,
                                      color: sel
                                          ? null
                                          : const Color(0x33FFFFFF),
                                      border: lv == cur
                                          ? Border.all(
                                              color: t.accent, width: 2)
                                          : null,
                                    ),
                                    child: Text('$_name$lv',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: sel
                                              ? Colors.white
                                              : Colors.white70,
                                        )),
                                  ),
                                );
                              },
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 16, 16, 16),
                              children: [
                                Text(
                                  active
                                      ? 'Your level: $_name$cur  ·  until ${_fmt(until)}'
                                      : 'Not active',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 14),
                                ),
                                const SizedBox(height: 14),
                                Center(child: _hexBadge(tier)),
                                const SizedBox(height: 10),
                                Text(names[_sel - 1],
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: tier.accent,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700)),
                                const SizedBox(height: 18),
                                Text('$_name$_sel Privileges',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700)),
                                const SizedBox(height: 14),
                                GridView.count(
                                  shrinkWrap: true,
                                  physics:
                                      const NeverScrollableScrollPhysics(),
                                  crossAxisCount: widget.svip ? 3 : 2,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  childAspectRatio: widget.svip ? .85 : 1.2,
                                  children: [
                                    for (final p in perks) _perkTile(tier, p),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                            color: const Color(0xFF070B1E),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('Your coins: ${_fmtNum(coins)}',
                                    style: const TextStyle(
                                        color: Colors.white70)),
                                const SizedBox(height: 8),
                                Material(
                                  borderRadius: BorderRadius.circular(28),
                                  clipBehavior: Clip.antiAlias,
                                  child: Ink(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: canTap
                                            ? const [
                                                Color(0xFFE9B965),
                                                Color(0xFFFF9A3C)
                                              ]
                                            : const [
                                                Color(0xFF555566),
                                                Color(0xFF444455)
                                              ],
                                      ),
                                    ),
                                    child: InkWell(
                                      onTap: canTap ? onTap : null,
                                      child: Container(
                                        height: 52,
                                        alignment: Alignment.center,
                                        child: _busy
                                            ? const SizedBox(
                                                width: 22,
                                                height: 22,
                                                child:
                                                    CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color: Colors.white))
                                            : Text(btn,
                                                style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 16,
                                                    fontWeight:
                                                        FontWeight.w700)),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
