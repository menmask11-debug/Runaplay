import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Coins Seller اسکرین: وہ سارے یوزرز جنہیں ایڈمن نے Coin Seller (Recharge Agency)
/// بنایا ہے (users میں isCoinSeller == true)۔ جس کے sellerCoins زیادہ ہوں وہ سب سے اوپر۔
/// سیلر اپنا نمبر Me > Recharge Agency میں ایڈٹ کرتا ہے۔
/// نمبر یا ID پر ٹیپ کرنے سے کاپی ہو جاتی ہے۔
///
/// تصویریں: coins_seller_bg.png (پوری اسکرین کی بیک گراؤنڈ، 720x1520)
///          seller_card_frame.png (ہر کارڈ کا سنہری فریم، 676x174)
const Color _gold = Color(0xFFFFC83D);
const Color _navy1 = Color(0xFF0B2A6B);

const Map<String, String> _flags = {
  'Pakistan': '🇵🇰',
  'India': '🇮🇳',
  'Bangladesh': '🇧🇩',
  'Philippines': '🇵🇭',
  'Malaysia': '🇲🇾',
  'Myanmar': '🇲🇲',
};

String _s(dynamic v) => (v ?? '').toString().trim();

String _fmtCoins(int n) {
  if (n >= 1000000000) return '${(n / 1000000000).toStringAsFixed(2)}B';
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(2)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(2)}K';
  return '$n';
}

/// Online صرف تب جب سیلر کی ایپ کھلی ہو (isOnline) اور lastSeen تازہ ہو۔
/// ایپ اچانک بند ہو جائے تو 3 منٹ بعد خود Offline ہو جاتا ہے۔
bool _isOnline(Map<String, dynamic> d) {
  if (d['isOnline'] != true) return false;
  final seen = d['lastSeen'];
  if (seen is! Timestamp) return true; // server time ابھی لکھا جا رہا ہے
  return DateTime.now().difference(seen.toDate()).inMinutes < 3;
}

class CoinsSellerScreen extends StatefulWidget {
  const CoinsSellerScreen({super.key});

  @override
  State<CoinsSellerScreen> createState() => _CoinsSellerScreenState();
}

class _CoinsSellerScreenState extends State<CoinsSellerScreen> {
  final _query = FirebaseFirestore.instance
      .collection('users')
      .where('isCoinSeller', isEqualTo: true);
  late final _sellers = _query.snapshots();
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    // Online/Offline خود تازہ ہوتا رہے
    _refresh = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid;
    final screenW = MediaQuery.of(context).size.width;
    // بیک گراؤنڈ میں تخت والی تصویر کی اونچائی تقریباً 690/720 چوڑائی ہے،
    // لسٹ اس کے نیچے سے شروع ہوتی ہے
    final listTop = screenW * 690 / 720;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: const Color(0xFF0E1A2E),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: Colors.white,
        title: const Text('Coins Seller',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22,
                shadows: [Shadow(blurRadius: 6, color: Colors.black54)])),
      ),
      body: Stack(
        children: [
          // پوری اسکرین کی بیک گراؤنڈ تصویر
          Positioned.fill(
            child: Align(
              alignment: Alignment.topCenter,
              child: Image.asset(
                'coins_seller_bg.png',
                width: double.infinity,
                fit: BoxFit.fitWidth,
                alignment: Alignment.topCenter,
              ),
            ),
          ),
          Positioned.fill(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _sellers,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                      child: Text('${snap.error}',
                          style: const TextStyle(color: Colors.white70)));
                }
                if (!snap.hasData) {
                  return const Center(
                      child: CircularProgressIndicator(color: _gold));
                }
                // زیادہ sellerCoins والا سب سے اوپر
                final docs = snap.data!.docs.toList()
                  ..sort((a, b) {
                    final ca = ((a.data()['sellerCoins'] ?? 0) as num).toInt();
                    final cb = ((b.data()['sellerCoins'] ?? 0) as num).toInt();
                    return cb.compareTo(ca);
                  });
                if (docs.isEmpty) {
                  return Padding(
                    padding: EdgeInsets.only(top: listTop),
                    child: const Align(
                      alignment: Alignment.topCenter,
                      child: Text('No coin sellers yet',
                          style: TextStyle(color: Colors.white70)),
                    ),
                  );
                }
                return ListView.builder(
                  padding: EdgeInsets.fromLTRB(10, listTop, 10, 24),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final d = docs[i].data();
                    final uid = docs[i].id;
                    final name = _s(d['name']).isNotEmpty
                        ? _s(d['name'])
                        : (_s(d['displayName']).isNotEmpty
                            ? _s(d['displayName'])
                            : 'User');
                    final photo = _s(d['photoUrl']).isNotEmpty
                        ? _s(d['photoUrl'])
                        : _s(d['photoURL']);
                    final phone = _s(d['sellerPhone']);
                    return _SellerCard(
                      name: name,
                      photo: photo,
                      displayId: _s(d['displayId']),
                      flag: _flags[_s(d['country'])] ?? '🌍',
                      phone: phone,
                      coins: ((d['sellerCoins'] ?? 0) as num).toInt(),
                      online: uid == myUid || _isOnline(d),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SellerCard extends StatelessWidget {
  final String name, photo, displayId, flag, phone;
  final int coins;
  final bool online;

  const _SellerCard({
    required this.name,
    required this.photo,
    required this.displayId,
    required this.flag,
    required this.phone,
    required this.coins,
    required this.online,
  });

  void _copy(BuildContext context, String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$label copied: $value'),
        duration: const Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photo.startsWith('http');
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      child: Stack(
        children: [
          // سنہری فریم (کونے اپنی جگہ، بیچ کا حصہ کھنچتا ہے)
          Positioned.fill(
            child: Image.asset(
              'seller_card_frame.png',
              scale: 2.0,
              fit: BoxFit.fill,
              centerSlice: const Rect.fromLTRB(44, 44, 632, 130),
              filterQuality: FilterQuality.high,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 29,
                  backgroundColor: _gold,
                  child: CircleAvatar(
                    radius: 26,
                    backgroundColor: Colors.grey.shade800,
                    backgroundImage: hasPhoto ? NetworkImage(photo) : null,
                    child: hasPhoto
                        ? null
                        : const Icon(Icons.person, color: Colors.white70),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: Text(name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(width: 4),
                        Text(flag),
                      ]),
                      const SizedBox(height: 3),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: displayId.isEmpty
                            ? null
                            : () => _copy(context, displayId, 'ID'),
                        child: Row(children: [
                        // سنہری ID بیج
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                colors: [Color(0xFFFFE27A), Color(0xFFE09A12)]),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Text('ID',
                              style: TextStyle(
                                  color: Color(0xFF5A3A00),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900)),
                        ),
                        const SizedBox(width: 6),
                        Text('ID:$displayId',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 14)),
                      ]),
                      ),
                      const SizedBox(height: 2),
                      // پورا نمبر ہمیشہ دکھے: جگہ کم ہو تو لکھائی خود چھوٹی ہو جاتی ہے،
                      // کٹتی نہیں
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: phone.isEmpty
                            ? null
                            : () => _copy(context, phone, 'Number'),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const _WhatsAppLogo(),
                            const SizedBox(width: 6),
                            Text(phone.isEmpty ? 'No number yet' : phone,
                                softWrap: false,
                                style: TextStyle(
                                    fontSize: 14,
                                    color: phone.isEmpty
                                        ? Colors.white38
                                        : Colors.white)),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
                // ایپ کا اپنا کوائن آئیکن (coin.png) اور اس کے نیچے حالت
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Image.asset('coin.png', width: 22, height: 22),
                      const SizedBox(width: 3),
                      Text(_fmtCoins(coins),
                          style: const TextStyle(
                              color: _gold,
                              fontSize: 17,
                              fontWeight: FontWeight.w800)),
                    ]),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color:
                                online ? Colors.greenAccent : Colors.white54,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          online ? 'Online' : 'Offline',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11),
                        ),
                      ]),
                    ),
                  ],
                ),
                const Icon(Icons.chevron_right, color: _gold, size: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// واٹس ایپ لوگو: گول بلبلہ، نیچے نوک اور اندر فون
class _WhatsAppLogo extends StatelessWidget {
  const _WhatsAppLogo();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 18,
      height: 18,
      child: CustomPaint(
        painter: _BubblePainter(),
        child: Center(child: Icon(Icons.call, size: 10, color: Colors.white)),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.09
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(w * 0.05, w * 0.95)
      ..lineTo(w * 0.15, w * 0.68)
      ..arcToPoint(Offset(w * 0.32, w * 0.85),
          radius: Radius.circular(w * 0.45),
          largeArc: true,
          clockwise: true)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
