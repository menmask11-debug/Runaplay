import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'recharge_screen.dart';

const Color _ink = Color(0xFF3A2556);
const Color _purple = Color(0xFF6A2BC2);

/// کوائن کا آئیکن (coin.png) - ہر جگہ ایک ہی تصویر
Widget _coinIcon(double size) => Image.asset(
      'coin.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );

// ---------------------------------------------------------------------------
// WALLET SCREEN
// ---------------------------------------------------------------------------
class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: const Color(0xFFFFF7FF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: _ink,
        title: const Text(
          'Wallet',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 22),
        ),
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFA574FF), Color(0xFFEBDDFF), Color(0xFFFFF7FF)],
            stops: [0.0, 0.25, 0.5],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, kToolbarHeight + 44, 16, 32),
            children: [
              _coinsCard(context, uid),
              const SizedBox(height: 26),
              Row(
                children: [
                  Expanded(child: _package(context, '400000', '\$1.00')),
                  const SizedBox(width: 12),
                  Expanded(child: _package(context, '2000000', '\$5.00')),
                ],
              ),
              const SizedBox(height: 18),
              _rechargeBanner(context),
            ],
          ),
        ),
      ),
    );
  }

  // ---- ریچارج اسکرین کھولنا ----
  void _openRecharge(BuildContext context, int packCoins) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RechargeScreen(packCoins: packCoins),
      ),
    );
  }

  // ---- بینر پر ٹیپ: پیک چننے کی شیٹ ----
  void _choosePack(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFFFF7FF),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            const Text(
              'Choose a pack',
              style: TextStyle(
                color: _ink,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: _coinIcon(30),
              title: const Text('400000',
                  style: TextStyle(
                      color: _ink, fontWeight: FontWeight.w700, fontSize: 20)),
              trailing: const Text('\$1.00',
                  style: TextStyle(
                      color: _purple,
                      fontWeight: FontWeight.w600,
                      fontSize: 20)),
              onTap: () {
                Navigator.pop(sheetCtx);
                _openRecharge(context, 400000);
              },
            ),
            ListTile(
              leading: _coinIcon(30),
              title: const Text('2000000',
                  style: TextStyle(
                      color: _ink, fontWeight: FontWeight.w700, fontSize: 20)),
              trailing: const Text('\$5.00',
                  style: TextStyle(
                      color: _purple,
                      fontWeight: FontWeight.w600,
                      fontSize: 20)),
              onTap: () {
                Navigator.pop(sheetCtx);
                _openRecharge(context, 2000000);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  // ---- Coins card (کونے والا کارڈ + کوائنز کا ڈھیر) ----
  Widget _coinsCard(BuildContext context, String? uid) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CustomPaint(
          painter: _CoinCardPainter(),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'My Gold Coins',
                        style: TextStyle(
                            color: _ink,
                            fontSize: 20,
                            fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 14),
                      uid == null
                          ? _coinText('0')
                          : StreamBuilder<
                              DocumentSnapshot<Map<String, dynamic>>>(
                              stream: FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(uid)
                                  .snapshots(),
                              builder: (context, snap) {
                                final coins =
                                    ((snap.data?.data()?['coins'] ?? 0) as num)
                                        .toInt();
                                return _coinText('$coins');
                              },
                            ),
                    ],
                  ),
                ),
              ),
              InkWell(
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(28)),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const _CoinRecordsScreen()),
                ),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  decoration: const BoxDecoration(
                    color: Color(0x22A574FF),
                    borderRadius:
                        BorderRadius.vertical(bottom: Radius.circular(28)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.receipt_long_rounded,
                          color: _purple, size: 28),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Text(
                          'Coin records',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0x33A574FF),
                        ),
                        child: const Icon(Icons.chevron_right_rounded,
                            color: _purple, size: 28),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // کارڈ کے اوپر کوائنز کا ڈھیر
        Positioned(
          right: 18,
          top: -34,
          child: SizedBox(
            width: 110,
            height: 80,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  top: 24,
                  child: Transform.rotate(angle: -0.25, child: _coinIcon(52)),
                ),
                Positioned(
                  left: 52,
                  top: 28,
                  child: Transform.rotate(angle: 0.2, child: _coinIcon(50)),
                ),
                Positioned(
                  left: 22,
                  top: 4,
                  child: Transform.rotate(angle: 0.05, child: _coinIcon(62)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _coinText(String v) {
    return Text(
      v,
      style: const TextStyle(
        fontSize: 52,
        fontWeight: FontWeight.w700,
        color: _ink,
        height: 1.0,
      ),
    );
  }

  // ---- Coin package ----
  Widget _package(BuildContext context, String coins, String price) {
    return GestureDetector(
      onTap: () => _openRecharge(context, int.parse(coins)),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          color: const Color(0xFFF3EDF7),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _coinIcon(30),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      coins,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              price,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w600,
                color: _purple,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Recharge banner ----
  // اگر recharge_banner.png موجود ہو تو وہ دکھے گی، ورنہ نیچے والا کوڈ سے بنا بینر
  Widget _rechargeBanner(BuildContext context) {
    return GestureDetector(
      onTap: () => _choosePack(context),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Image.asset(
          'recharge_banner.png',
          width: double.infinity,
          fit: BoxFit.fitWidth,
          errorBuilder: (_, __, ___) => _fallbackBanner(),
        ),
      ),
    );
  }

  Widget _fallbackBanner() {
    return Container(
      height: 140,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8A4BF0), Color(0xFF3A1478)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -10,
            bottom: -20,
            child: _coinIcon(150),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShaderMask(
                  shaderCallback: (r) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFFFFF), Color(0xFFFFC83D)],
                  ).createShader(r),
                  child: const Text(
                    'Recharge',
                    style: TextStyle(
                      fontSize: 44,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: const Color(0x55FFFFFF),
                    border: Border.all(color: Colors.white70),
                  ),
                  child: const Text(
                    'Online Payment',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// کارڈ کی شکل: اوپر دائیں طرف نیچے اترا ہوا کونا
// ---------------------------------------------------------------------------
class _CoinCardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const r = 28.0;
    const tab = 46.0;
    final cx = w * 0.70;

    final path = Path()
      ..moveTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(cx - 34, 0)
      ..cubicTo(cx - 4, 0, cx + 4, tab, cx + 34, tab)
      ..lineTo(w - r, tab)
      ..quadraticBezierTo(w, tab, w, tab + r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..close();

    canvas.drawShadow(path, const Color(0x668A5BE0), 10, false);

    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFF4DF), Color(0xFFF3E8FF), Color(0xFFE4D5FF)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(path, fill);

    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0x66B28CFF);
    canvas.drawPath(path, border);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// COIN RECORDS SCREEN
// users/{uid}/coin_records mein: amount (number), note (text), createdAt
// ---------------------------------------------------------------------------
class _CoinRecordsScreen extends StatelessWidget {
  const _CoinRecordsScreen();

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFFFF7FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFA574FF),
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Text('Coin records'),
      ),
      body: uid == null
          ? const Center(
              child: Text('Please login', style: TextStyle(color: _ink)))
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .collection('coin_records')
                  .orderBy('createdAt', descending: true)
                  .limit(100)
                  .snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Error: ${snap.error}',
                          style: const TextStyle(color: _ink)),
                    ),
                  );
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'No coin records yet.',
                      style: TextStyle(color: _ink, fontSize: 16),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final d = docs[i].data();
                    final amount = ((d['amount'] ?? 0) as num).toInt();
                    final note = (d['note'] ?? '') as String;
                    final ts = d['createdAt'];
                    final when = ts is Timestamp
                        ? ts.toDate().toString().substring(0, 16)
                        : '';
                    final plus = amount >= 0;
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: const Color(0xFFF3EDF7),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  note.isEmpty ? 'Coins' : note,
                                  style: const TextStyle(
                                    color: _ink,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  when,
                                  style: const TextStyle(
                                      color: Color(0xFF8E8499), fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            plus ? '+$amount' : '$amount',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: plus
                                  ? const Color(0xFF2E9B5B)
                                  : const Color(0xFFD33F5F),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
