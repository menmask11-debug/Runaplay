import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const Color _page = Color(0xFFFEFAF4);
const Color _ink = Color(0xFF341C0E);
const Color _brown = Color(0xFF9A6A3C);

/// دونوں صفحوں کا ایک جیسا ٹاپ بار
AppBar _bar(String title, [List<Widget>? actions]) => AppBar(
      backgroundColor: _page,
      foregroundColor: _ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      centerTitle: false,
      titleSpacing: 0,
      title: Text(title,
          style: const TextStyle(
              color: _ink, fontSize: 21, fontWeight: FontWeight.w700)),
      actions: actions,
    );

// ---------------------------------------------------------------------------
// WALLET SCREEN
// ---------------------------------------------------------------------------
class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    // اسکرین شاٹ 841 چوڑا تھا، ناپ اسی حساب سے
    final u = MediaQuery.of(context).size.width / 841;

    return Scaffold(
      backgroundColor: _page,
      appBar: _bar('Wallet', [
        IconButton(
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const _TransactionsScreen())),
          icon: Image.asset('wallet_stats.png', width: 58 * u),
        ),
        SizedBox(width: 40 * u),
      ]),
      body: ListView(
        padding: EdgeInsets.fromLTRB(38 * u, 30 * u, 38 * u, 40 * u),
        children: [
          SizedBox(
            height: 342 * u,
            child: Stack(children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(46 * u),
                  child: Image.asset('wallet_card.png', fit: BoxFit.fill),
                ),
              ),
              Positioned(
                left: 47 * u,
                top: 140 * u,
                width: 420 * u,
                height: 115 * u,
                child: uid == null
                    ? _balance('0', u)
                    : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        stream: FirebaseFirestore.instance
                            .collection('users')
                            .doc(uid)
                            .snapshots(),
                        builder: (context, snap) => _balance(
                            '${((snap.data?.data()?['coins'] ?? 0) as num).toInt()}',
                            u),
                      ),
              ),
            ]),
          ),
          SizedBox(height: 52 * u),
          Text('Coin Packages',
              style: TextStyle(
                  color: _ink, fontSize: 40 * u, fontWeight: FontWeight.w700)),
          SizedBox(height: 26 * u),
          _package(context, u, '400000', '\$1.0'),
          SizedBox(height: 22 * u),
          _package(context, u, '2000000', '\$5.0'),
        ],
      ),
    );
  }

  Widget _balance(String v, double u) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(v,
            style: TextStyle(
                color: _ink,
                fontSize: 100 * u,
                fontWeight: FontWeight.w800,
                height: 1.1)),
      );

  // ---- ریچارج: ابھی Coming Soon ----
  void _comingSoon(BuildContext context) {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Coming Soon'),
        content: const Text('ریچارج کی سہولت جلد دستیاب ہوگی۔'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('OK')),
        ],
      ),
    );
  }

  Widget _package(
          BuildContext context, double u, String coins, String price) =>
      GestureDetector(
        onTap: () => _comingSoon(context),
        child: Container(
          height: 274 * u,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(36 * u),
            border: Border.all(color: const Color(0xFFF8C3D8), width: 1.2),
          ),
          child: Stack(children: [
            Positioned(
              left: 37 * u,
              top: 32 * u,
              child: Text(coins,
                  style: TextStyle(
                      color: _ink,
                      fontSize: 54 * u,
                      fontWeight: FontWeight.w800)),
            ),
            Positioned(
              left: 37 * u,
              top: 112 * u,
              child: Text('coins',
                  style: TextStyle(color: _brown, fontSize: 32 * u)),
            ),
            Positioned(
              left: 36 * u,
              top: 186 * u,
              height: 63 * u,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 20 * u),
                decoration: BoxDecoration(
                  color: const Color(0xFFFCDBE7),
                  borderRadius: BorderRadius.circular(18 * u),
                ),
                child: Row(children: [
                  Text(price,
                      style: TextStyle(
                          color: _ink,
                          fontSize: 32 * u,
                          fontWeight: FontWeight.w600)),
                  SizedBox(width: 24 * u),
                  Icon(Icons.arrow_forward_ios,
                      size: 30 * u, color: const Color(0xFFB0306C)),
                ]),
              ),
            ),
            Positioned(
              right: 25 * u,
              top: 61 * u,
              child: Image.asset('wallet_coin.png', width: 118 * u),
            ),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
// TRANSACTIONS
// users/{uid}/coin_records mein: amount (number), note (text), createdAt
// ---------------------------------------------------------------------------
class _TransactionsScreen extends StatefulWidget {
  const _TransactionsScreen();

  @override
  State<_TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<_TransactionsScreen> {
  int _tab = 0; // 0 All, 1 Income, 2 Expenses
  final _uid = FirebaseAuth.instance.currentUser?.uid;
  late final Stream<QuerySnapshot<Map<String, dynamic>>>? _stream = _uid == null
      ? null
      : FirebaseFirestore.instance
          .collection('users')
          .doc(_uid)
          .collection('coin_records')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots();

  Widget _tabButton(int i, String label) => Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _tab = i),
          child: Container(
            alignment: Alignment.center,
            decoration: _tab == i
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFFF0D2), Color(0xFFF4D49C)]),
                  )
                : null,
            child: Text(label,
                style: TextStyle(
                    color: _tab == i ? _ink : _brown,
                    fontSize: 13,
                    fontWeight: _tab == i ? FontWeight.w700 : FontWeight.w500)),
          ),
        ),
      );

  Widget _empty(String text) => Align(
        alignment: const Alignment(0, -0.55),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('wallet_empty.png', width: 52),
          const SizedBox(height: 16),
          Text(text, style: const TextStyle(color: _brown, fontSize: 15)),
        ]),
      );

  Widget _record(Map<String, dynamic> d) {
    final amount = ((d['amount'] ?? 0) as num).toInt();
    final note = '${d['note'] ?? ''}';
    final ts = d['createdAt'];
    final when =
        ts is Timestamp ? ts.toDate().toString().substring(0, 16) : '';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xFFF5EADB),
      ),
      child: Row(children: [
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(note.isEmpty ? 'Coins' : note,
                    style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w600,
                        fontSize: 15)),
                const SizedBox(height: 2),
                Text(when,
                    style: const TextStyle(color: _brown, fontSize: 12)),
              ]),
        ),
        Text(amount >= 0 ? '+$amount' : '$amount',
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: amount >= 0
                    ? const Color(0xFF2E9B5B)
                    : const Color(0xFFD33F5F))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _page,
      appBar: _bar('Transactions'),
      body: Column(children: [
        Container(
          height: 48,
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFFF5E9D9),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _tabButton(0, 'All'),
                _tabButton(1, 'Income'),
                _tabButton(2, 'Expenses'),
              ]),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _stream,
            builder: (context, snap) {
              if (snap.hasError) return _empty('Could not load');
              if (_stream != null && !snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final list =
                  (snap.data?.docs ?? []).map((d) => d.data()).where((d) {
                final amount = (d['amount'] ?? 0) as num;
                return _tab == 0 || (_tab == 1 ? amount > 0 : amount < 0);
              }).toList();
              if (list.isEmpty) return _empty('no data');
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [for (final d in list) _record(d)],
              );
            },
          ),
        ),
      ]),
    );
  }
}
