import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'leaderboard.dart';

// یہ وہی ای میل ہو جو فائر بیس رولز میں isOwner() میں لکھی ہے
const String kOwnerEmail = 'owner@runaplay-admin.com';

/// پینڈنگ ریچارج ریکوئسٹس دیکھنے اور منظور/رد کرنے کی اسکرین۔
/// صرف اونر اکاؤنٹ سے چلتی ہے۔ سرور کی ضرورت نہیں، سب کچھ ایپ سے ہوتا ہے۔
class AdminRechargeScreen extends StatelessWidget {
  const AdminRechargeScreen({super.key});

  void _snack(BuildContext c, String t) =>
      ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _approve(BuildContext context, String id) async {
    final db = FirebaseFirestore.instance;
    final reqRef = db.collection('recharge_requests').doc(id);
    try {
      var userId = '';
      var paid = 0;
      await db.runTransaction((t) async {
        final snap = await t.get(reqRef);
        if (!snap.exists) throw 'ریکوئسٹ نہیں ملی';
        final r = snap.data()!;
        if (r['status'] != 'pending') throw 'یہ ریکوئسٹ پہلے ہی نمٹ چکی ہے';

        final coins = (r['packCoins'] as num).toInt();
        if (coins != 400000 && coins != 2000000) throw 'غلط پیک';

        final userRef = db.collection('users').doc(r['userId'] as String);
        t.update(reqRef, {
          'status': 'approved',
          'reviewedAt': FieldValue.serverTimestamp(),
          'reviewedBy': FirebaseAuth.instance.currentUser!.uid,
        });
        t.update(userRef, {'coins': FieldValue.increment(coins)});
        userId = userRef.id;
        paid = coins;
        // Coin records اسکرین amount / note / createdAt پڑھتی ہے
        t.set(userRef.collection('coin_records').doc(), {
          'amount': coins,
          'note': 'Recharge (${r['method']})',
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
      await addRechargeToRanks(userId, paid);
      if (context.mounted) _snack(context, 'منظور ہو گئی، کوائنز دے دیے گئے');
    } catch (e) {
      if (context.mounted) _snack(context, '$e');
    }
  }

  Future<void> _reject(BuildContext context, String id) async {
    final db = FirebaseFirestore.instance;
    final reqRef = db.collection('recharge_requests').doc(id);
    try {
      await db.runTransaction((t) async {
        final snap = await t.get(reqRef);
        if (!snap.exists) throw 'ریکوئسٹ نہیں ملی';
        if (snap.data()!['status'] != 'pending') {
          throw 'یہ ریکوئسٹ پہلے ہی نمٹ چکی ہے';
        }
        t.update(reqRef, {
          'status': 'rejected',
          'rejectReason': '',
          'reviewedAt': FieldValue.serverTimestamp(),
          'reviewedBy': FirebaseAuth.instance.currentUser!.uid,
        });
      });
      if (context.mounted) _snack(context, 'رد کر دی گئی');
    } catch (e) {
      if (context.mounted) _snack(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email != kOwnerEmail) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pending Recharges')),
        body: const Center(child: Text('Not allowed')),
      );
    }

    final q = FirebaseFirestore.instance
        .collection('recharge_requests')
        .where('status', isEqualTo: 'pending');

    return Scaffold(
      appBar: AppBar(title: const Text('Pending Recharges')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: q.snapshots(),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs.toList()
            ..sort((a, b) {
              final ta = a.data()['createdAt'] as Timestamp?;
              final tb = b.data()['createdAt'] as Timestamp?;
              return (ta?.millisecondsSinceEpoch ?? 0)
                  .compareTo(tb?.millisecondsSinceEpoch ?? 0);
            });
          if (docs.isEmpty) {
            return const Center(child: Text('کوئی پینڈنگ ریکوئسٹ نہیں'));
          }
          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final d = docs[i];
              final r = d.data();
              return Card(
                margin: const EdgeInsets.all(8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${r['packCoins']} coins  (\$${r['amountUsd']})',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      Text('${r['method']}  |  TXN: ${r['txnId']}'),
                      SelectableText('User: ${r['userId']}'),
                      SelectableText('Sender: ${r['senderNumber']}'),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              onPressed: () => _approve(context, d.id),
                              child: const Text('Approve'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _reject(context, d.id),
                              child: const Text('Reject'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
