import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

const Color _pink = Color(0xFFFCA2DB);
const Color _gold = Color(0xFFE8B84A);

// تصویریں 720 پکسل چوڑائی پر کاٹی گئی ہیں؛ ہر چیز اسی کے حساب سے اسکیل ہوتی ہے
const double _w = 720;
const double _topH = 492;
const double _recvH = 320;
const double _bindH = 210;

/// Home اور Me → My Tool دونوں جگہ سے یہی فنکشن کال کریں۔
void openCpSpace(BuildContext context) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const CpSpaceScreen()),
  );
}

class CpSpaceScreen extends StatefulWidget {
  const CpSpaceScreen({super.key});

  @override
  State<CpSpaceScreen> createState() => _CpSpaceScreenState();
}

class _CpSpaceScreenState extends State<CpSpaceScreen> {
  Timer? _timer;
  Duration _left = Duration.zero;
  final int _cpValue = 0;

  @override
  void initState() {
    super.initState();
    _calc();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(_calc);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // مہینے کے آخر تک کاؤنٹ ڈاؤن (ہر مہینے CP ویلیو ری سیٹ ہوتی ہے)
  void _calc() {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month + 1, 1);
    _left = end.difference(now);
  }

  void _snack(String t) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  void _rules() {
    showDialog(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
          decoration: BoxDecoration(
            color: const Color(0xFFB5176F),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _gold, width: 3),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Center(
                  child: Text('CP Rules',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                ),
                SizedBox(height: 14),
                _RuleText('How to bind the cp relationship?', bold: true),
                _RuleText('1. Each user can only bind once.'),
                _RuleText(
                    '2. Initiate an invitation to a friend, and after the other party agrees, you will immediately become a cp; the other party will receive your wedding gift.'),
                _RuleText(
                    '3. If the other party refuses, the gold coins used to initiate the invitation will be returned to your account.'),
                _RuleText(
                    '4. If the other party does not respond within 24 hours, the invitation will automatically disappear and need to be re-initiated.'),
                SizedBox(height: 8),
                _RuleText('How to unbind cp?', bold: true),
                _RuleText(
                    'Initiating a cancellation in the cp space will immediately terminate the cp relationship.'),
                SizedBox(height: 8),
                _RuleText('Note: The monthly CP value will be reset.'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------- ہیڈر (بینر + ٹائمر + Rules) ----------
  Widget _timerItem(double s, double cx, int v, String label) {
    return Stack(
      children: [
        Positioned(
          left: (cx - 60) * s,
          top: (713 - 28) * s,
          width: 120 * s,
          height: 56 * s,
          child: Center(
            child: Text(
              '$v',
              style: TextStyle(
                fontSize: 34 * s,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                shadows: const [
                  Shadow(color: Color(0xFFE0407A), blurRadius: 4),
                  Shadow(color: Color(0xFFE0407A), blurRadius: 2),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: (cx - 80) * s,
          top: (801 - 18) * s,
          width: 160 * s,
          height: 36 * s,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 25 * s,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFC8327F),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _header(double s) {
    final d = _left.inDays;
    final h = _left.inHours % 24;
    final m = _left.inMinutes % 60;
    final sec = _left.inSeconds % 60;
    return SizedBox(
      width: _w * s,
      height: 843 * s,
      child: Stack(
        children: [
          Positioned.fill(
              child: Image.asset('cp_header.png', fit: BoxFit.fill)),
          _timerItem(s, 100, d, 'Days'),
          _timerItem(s, 271, h, 'Hours'),
          _timerItem(s, 443, m, 'Minutes'),
          _timerItem(s, 614, sec, 'Seconds'),
          Positioned(
            left: 575 * s,
            top: 520 * s,
            width: 145 * s,
            height: 70 * s,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _rules,
            ),
          ),
        ],
      ),
    );
  }

  // ---------- فریم (اوپر + درمیان + نیچے کا بٹن) ----------
  Widget _frame({
    required double s,
    required String title,
    required double midH,
    required String bottom,
    required double bottomH,
    required Rect btn,
    required VoidCallback onBtn,
    required double contentTop,
    required Widget content,
  }) {
    final total = _topH + midH + bottomH;
    return SizedBox(
      width: _w * s,
      height: total * s,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            width: _w * s,
            height: _topH * s + 1,
            child: Image.asset('cp_frame_top.png', fit: BoxFit.fill),
          ),
          Positioned(
            left: 0,
            top: _topH * s,
            width: _w * s,
            height: midH * s + 1,
            child: Image.asset('cp_frame_mid.png', fit: BoxFit.fill),
          ),
          Positioned(
            left: 0,
            top: (_topH + midH) * s,
            width: _w * s,
            height: bottomH * s,
            child: Image.asset(bottom, fit: BoxFit.fill),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: (259 - 28) * s,
            height: 56 * s,
            child: Center(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 38 * s,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF6E0A1E),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: contentTop * s,
            width: _w * s,
            child: content,
          ),
          Positioned(
            left: btn.left * s,
            top: (_topH + midH + btn.top) * s,
            width: btn.width * s,
            height: btn.height * s,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onBtn,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ring(double d, Widget child, Color bg) {
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: bg,
        border: Border.all(color: _gold, width: 4),
      ),
      child: ClipOval(child: child),
    );
  }

  Widget _myAvatar(double d) {
    final u = FirebaseAuth.instance.currentUser;
    final url = u?.photoURL;
    final name = (u?.displayName ?? '').trim();
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final fallback = Center(
      child: Text(initial,
          style: TextStyle(fontSize: d * 0.4, color: Colors.white)),
    );
    return _ring(
      d,
      (url != null && url.isNotEmpty)
          ? Image.network(url,
              fit: BoxFit.cover, errorBuilder: (c, e, s) => fallback)
          : fallback,
      Colors.black,
    );
  }

  Widget _partnerAvatar(double d) {
    return _ring(
      d,
      Icon(Icons.person, size: d * 0.5, color: Colors.white70),
      const Color(0xFFC3C6CC),
    );
  }

  Widget _cpContent(double s) {
    return SizedBox(
      width: _w * s,
      height: 227 * s,
      child: Stack(
        children: [
          Positioned(left: 80 * s, top: 25 * s, child: _myAvatar(185 * s)),
          Positioned(
              left: 455 * s, top: 25 * s, child: _partnerAvatar(185 * s)),
          Positioned(
            left: 262 * s,
            top: 0,
            width: 194 * s,
            height: 227 * s,
            child: Stack(
              children: [
                Positioned.fill(
                    child: Image.asset('cp_heart.png', fit: BoxFit.fill)),
                Positioned(
                  left: 0,
                  right: 0,
                  top: (129 - 18) * s,
                  height: 36 * s,
                  child: Center(
                    child: Text(
                      '$_cpValue',
                      style: TextStyle(
                        fontSize: 26 * s,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFFFFE08A),
                      ),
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

  Widget _card(String asset, double s) {
    return Image.asset(asset, width: 220 * s, height: 220 * s);
  }

  Widget _row2(String a, String b, double s) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [_card(a, s), SizedBox(width: 24 * s), _card(b, s)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.of(context).size.width / _w;
    return Scaffold(
      backgroundColor: _pink,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Text('cp space', style: TextStyle(fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(_calc),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _header(s),
          // ---- CP ----
          _frame(
            s: s,
            title: 'CP',
            midH: 134,
            bottom: 'cp_frame_bottom_bind.png',
            bottomH: _bindH,
            btn: const Rect.fromLTWH(212, 78, 284, 125),
            onBtn: () => _snack('Bind CP is coming soon'),
            contentTop: 392,
            content: _cpContent(s),
          ),
          // ---- 1M ----
          _frame(
            s: s,
            title: '1M',
            midH: 210,
            bottom: 'cp_frame_bottom_receive.png',
            bottomH: _recvH,
            btn: const Rect.fromLTWH(218, 25, 284, 135),
            onBtn: () => _snack('Reach 1M CP value to receive'),
            contentTop: 376,
            content: _row2(
                'cp_card_headwear_3d_a.png', 'cp_card_headwear_3d_b.png', s),
          ),
          // ---- 10M ----
          _frame(
            s: s,
            title: '10M',
            midH: 424,
            bottom: 'cp_frame_bottom_receive.png',
            bottomH: _recvH,
            btn: const Rect.fromLTWH(218, 25, 284, 135),
            onBtn: () => _snack('Reach 10M CP value to receive'),
            contentTop: 376,
            content: Column(
              children: [
                _row2('cp_card_headwear_5d_a.png', 'cp_card_headwear_5d_b.png',
                    s),
                SizedBox(height: 25 * s),
                _card('cp_card_vehicle_5d.png', s),
              ],
            ),
          ),
          SizedBox(height: 20 * s),
        ],
      ),
    );
  }
}

class _RuleText extends StatelessWidget {
  final String text;
  final bool bold;
  const _RuleText(this.text, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          color: Colors.white,
          fontSize: 13.5,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }
}
