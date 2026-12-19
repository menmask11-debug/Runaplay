import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

const Color _pink = Color(0xFFF9A8DC);
const Color _wine = Color(0xFF8E0A3A);
const Color _cardWine = Color(0xFF7A0830);
const Color _gold = Color(0xFFE8B84A);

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

  // ہر مہینے کے آخر تک کاؤنٹ ڈاؤن (مہینے کی CP ویلیو ری سیٹ ہوتی ہے)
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

  Widget _countItem(int v, String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFE3F2), Color(0xFFFF8CC6)],
            ),
            border: Border.all(color: _gold, width: 2.5),
          ),
          child: Text('$v',
              style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFE0407A))),
        ),
        const SizedBox(height: 4),
        Text(label,
            style: const TextStyle(
                color: Color(0xFFE0407A), fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _header() {
    final d = _left.inDays;
    final h = _left.inHours % 24;
    final m = _left.inMinutes % 60;
    final s = _left.inSeconds % 60;
    return Container(
      height: 340,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFD6EC), _pink],
        ),
      ),
      child: Stack(
        children: [
          const Positioned(
              left: 10, top: 12, child: Text('🌹', style: TextStyle(fontSize: 48))),
          const Positioned(
              right: 10, top: 12, child: Text('🌹', style: TextStyle(fontSize: 48))),
          Positioned(
            right: 0,
            top: 120,
            child: GestureDetector(
              onTap: _rules,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF4FA3),
                  borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(20)),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: const Text('Rules',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
          const Align(
            alignment: Alignment(0, -0.35),
            child: Text(
              'CP\nSpace',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 66,
                height: 0.95,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                shadows: [
                  Shadow(
                      color: Color(0xFFE0409A),
                      blurRadius: 14,
                      offset: Offset(0, 4)),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 14,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _countItem(d, 'Days'),
                _countItem(h, 'Hours'),
                _countItem(m, 'Minutes'),
                _countItem(s, 'Seconds'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _frame(String title, Widget child) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 22),
            padding: const EdgeInsets.fromLTRB(14, 40, 14, 20),
            decoration: BoxDecoration(
              color: _wine,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: _gold, width: 3),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x55000000),
                    blurRadius: 8,
                    offset: Offset(0, 4)),
              ],
            ),
            child: child,
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 40, vertical: 6),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFFFFE3F2), Color(0xFFFFA6D2)]),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _gold, width: 2),
                ),
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: _wine)),
              ),
            ),
          ),
          const Positioned(
              left: -8, top: 28, child: Text('🌹', style: TextStyle(fontSize: 34))),
          const Positioned(
              right: -8, top: 28, child: Text('🌹', style: TextStyle(fontSize: 34))),
          const Positioned(
              left: -8,
              bottom: -6,
              child: Text('🌸', style: TextStyle(fontSize: 30))),
          const Positioned(
              right: -8,
              bottom: -6,
              child: Text('🌸', style: TextStyle(fontSize: 30))),
        ],
      ),
    );
  }

  Widget _goldButton(String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 9),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFFFFE08A), Color(0xFFD9A441)]),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFFFF1C2), width: 1.5),
        ),
        child: Text(label,
            style: const TextStyle(
                color: _wine, fontWeight: FontWeight.w900, fontSize: 15)),
      ),
    );
  }

  Widget _reward(String days, IconData icon, String label) {
    return Container(
      width: 104,
      height: 104,
      decoration: BoxDecoration(
        color: _cardWine,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFF5FA8), width: 2),
      ),
      child: Stack(
        children: [
          Align(
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 40, color: const Color(0xFFFFC2E2)),
                const SizedBox(height: 6),
                Text(label,
                    style: const TextStyle(
                        color: Color(0xFFFF8CC6),
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: const BoxDecoration(
                color: Color(0xFF12B7E8),
                borderRadius: BorderRadius.only(
                    topRight: Radius.circular(12),
                    bottomLeft: Radius.circular(10)),
              ),
              child: Text(days,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _myAvatar() {
    final u = FirebaseAuth.instance.currentUser;
    final url = u?.photoURL;
    final name = (u?.displayName ?? '').trim();
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black,
        border: Border.all(color: _gold, width: 3),
      ),
      child: ClipOval(
        child: (url != null && url.isNotEmpty)
            ? Image.network(url,
                fit: BoxFit.cover,
                errorBuilder: (c, e, s) => Center(
                    child: Text(initial,
                        style: const TextStyle(
                            fontSize: 32, color: Colors.white))))
            : Center(
                child: Text(initial,
                    style:
                        const TextStyle(fontSize: 32, color: Colors.white))),
      ),
    );
  }

  Widget _partnerAvatar() {
    return Container(
      width: 84,
      height: 84,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFD0D3D8),
        border: Border.all(color: _gold, width: 3),
      ),
      child: const Text('avatar', style: TextStyle(color: Colors.black54)),
    );
  }

  Widget _heart() {
    return Stack(
      alignment: Alignment.center,
      children: const [
        Icon(Icons.favorite, size: 86, color: Color(0xFFFF2D55)),
        Text('0',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: Color(0xFFFFE08A))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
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
          _header(),
          _frame(
            'CP',
            Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [_myAvatar(), _heart(), _partnerAvatar()],
                ),
                const SizedBox(height: 18),
                _goldButton('Bind CP', () => _snack('Bind CP is coming soon')),
              ],
            ),
          ),
          _frame(
            '1M',
            Column(
              children: [
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  alignment: WrapAlignment.center,
                  children: [
                    _reward('3 D', Icons.blur_circular, 'Headwear'),
                    _reward('3 D', Icons.circle_outlined, 'Headwear'),
                  ],
                ),
                const SizedBox(height: 18),
                _goldButton(
                    'Receive', () => _snack('Reach 1M CP value to receive')),
              ],
            ),
          ),
          _frame(
            '10M',
            Column(
              children: [
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  alignment: WrapAlignment.center,
                  children: [
                    _reward('5 D', Icons.blur_circular, 'Headwear'),
                    _reward('5 D', Icons.circle_outlined, 'Headwear'),
                    _reward('5 D', Icons.two_wheeler, 'vehicle'),
                  ],
                ),
                const SizedBox(height: 18),
                _goldButton(
                    'Receive', () => _snack('Reach 10M CP value to receive')),
              ],
            ),
          ),
          const SizedBox(height: 20),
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
