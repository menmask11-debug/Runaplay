import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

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
      backgroundColor: const Color(0xFF2E1F06),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: Colors.white,
        title: const Text(
          'Wallet',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF7B5615), Color(0xFF4A330B), Color(0xFF2E1F06)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _coinsCard(context, uid),
            const SizedBox(height: 16),
            _diamondsCard(uid),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _package(context, '800000', '\$1.00')),
                const SizedBox(width: 12),
                Expanded(child: _package(context, '4000000', '\$5.00')),
              ],
            ),
            const SizedBox(height: 16),
            _rechargeBanner(),
          ],
        ),
      ),
    );
  }

  // ---- Coins card ----
  Widget _coinsCard(BuildContext context, String? uid) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF936A22), Color(0xFF66460F)],
        ),
        border: Border.all(color: const Color(0x88FFD23F), width: 1.5),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'My Gold Coins',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      uid == null
                          ? _coinText('0')
                          : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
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
                _coinIcon(64),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0x33FFFFFF)),
          InkWell(
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(22)),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const _CoinRecordsScreen()),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  Icon(Icons.receipt_long_rounded, color: Color(0xFFFFE27A)),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Coin records',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios,
                      size: 16, color: Color(0xFFFFE27A)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _coinText(String v) {
    return ShaderMask(
      shaderCallback: (r) => const LinearGradient(
        colors: [Color(0xFFFFF3B8), Color(0xFFFFB82E)],
      ).createShader(r),
      child: Text(
        v,
        style: const TextStyle(
          fontSize: 44,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }

  // ---- Diamonds card ----
  Widget _diamondsCard(String? uid) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B3FA8), Color(0xFF16206B)],
        ),
        border: Border.all(color: const Color(0x8880D8FF), width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'My Diamonds',
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Earned from gifts you receive',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
                const SizedBox(height: 8),
                uid == null
                    ? _diamondText('0')
                    : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        stream: FirebaseFirestore.instance
                            .collection('users')
                            .doc(uid)
                            .snapshots(),
                        builder: (context, snap) {
                          final d =
                              ((snap.data?.data()?['diamonds'] ?? 0) as num)
                                  .toInt();
                          return _diamondText('$d');
                        },
                      ),
              ],
            ),
          ),
          const Icon(Icons.diamond_rounded,
              size: 56, color: Color(0xFF80D8FF)),
        ],
      ),
    );
  }

  Widget _diamondText(String v) {
    return ShaderMask(
      shaderCallback: (r) => const LinearGradient(
        colors: [Color(0xFFFFFFFF), Color(0xFF80D8FF)],
      ).createShader(r),
      child: Text(
        v,
        style: const TextStyle(
          fontSize: 38,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }

  // ---- Coin package ----
  Widget _package(BuildContext context, String coins, String price) {
    return GestureDetector(
      onTap: () => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Online payment coming soon')),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: const Color(0x22FFFFFF),
          border: Border.all(color: const Color(0x55FFD23F)),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _coinIcon(26),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      coins,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              price,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Color(0xFFFFE27A),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Recharge banner ----
  Widget _rechargeBanner() {
    return Container(
      height: 150,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE09A23), Color(0xFF664710), Color(0xFF7B5616)],
        ),
        border: Border.all(color: const Color(0xAAFFD23F), width: 2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            Positioned(
              right: -14,
              bottom: -22,
              child: Opacity(
                opacity: 0.4,
                child: _coinIcon(160),
              ),
            ),
            const Positioned(
              right: 70,
              top: 14,
              child: Icon(Icons.diamond_rounded,
                  size: 60, color: Color(0x6680D8FF)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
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
                      color: const Color(0xFF4A330B),
                      border: Border.all(color: const Color(0xFFFFD23F)),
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
      ),
    );
  }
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
      backgroundColor: const Color(0xFF2E1F06),
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A330B),
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Text('Coin records'),
      ),
      body: uid == null
          ? const Center(
              child: Text('Please login',
                  style: TextStyle(color: Colors.white70)))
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
                          style: const TextStyle(color: Colors.white70)),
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
                      style: TextStyle(color: Colors.white70, fontSize: 16),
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
                        borderRadius: BorderRadius.circular(14),
                        color: const Color(0x22FFFFFF),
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
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  when,
                                  style: const TextStyle(
                                      color: Colors.white54, fontSize: 12),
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
                                  ? const Color(0xFF5CE08A)
                                  : const Color(0xFFFF6B6B),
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
