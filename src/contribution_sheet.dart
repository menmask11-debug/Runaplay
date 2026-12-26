import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'leaderboard.dart';

const _cream = Color(0xFFF7EFE2);

/// ٹرافی دبانے پر: اس روم میں Day / Week / Month کی سینڈنگ
void showContributionRanking(
    BuildContext context, DocumentReference<Map<String, dynamic>> room) {
  var tab = 0;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFA222026),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => StatefulBuilder(builder: (c, setS) {
      final key = 'rank.${periodKeys()[tab]}';
      return SizedBox(
        height: 446,
        child: Column(children: [
          const SizedBox(height: 11),
          Container(width: 40, height: 3, color: Colors.white38),
          const SizedBox(height: 16),
          const Text('Contribution Ranking',
              style: TextStyle(
                  color: _cream, fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 15),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 26),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
                border: Border.all(color: Colors.white12),
                borderRadius: BorderRadius.circular(22)),
            child: Row(children: [
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setS(() => tab = i),
                    child: Container(
                      height: 30,
                      alignment: Alignment.center,
                      decoration: i == tab
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: const LinearGradient(colors: [
                                Color(0xFFF1DEBE),
                                Color(0xFFD3B488)
                              ]))
                          : null,
                      child: Text(const ['Day', 'Week', 'Month'][i],
                          style: TextStyle(
                              fontSize: 14,
                              color: i == tab
                                  ? const Color(0xFF3A2A14)
                                  : Colors.white60)),
                    ),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              key: ValueKey(tab),
              stream: room
                  .collection('contrib')
                  .orderBy(key, descending: true)
                  .limit(50)
                  .snapshots(),
              builder: (context, snap) {
                final docs = snap.data?.docs ?? [];
                if (docs.isEmpty) {
                  return Column(children: [
                    const SizedBox(height: 50),
                    Image.asset('rank_throne.png', width: 112),
                    const SizedBox(height: 18),
                    const Text('no data',
                        style:
                            TextStyle(color: Colors.white54, fontSize: 14)),
                  ]);
                }
                return ListView.builder(
                  padding: const EdgeInsets.only(top: 8),
                  itemCount: docs.length,
                  itemBuilder: (_, i) => _Row(
                      i + 1,
                      docs[i].id,
                      (docs[i].data()['rank'] as Map)[periodKeys()[tab]]
                          as num),
                );
              },
            ),
          ),
        ]),
      );
    }),
  );
}

class _Row extends StatelessWidget {
  final int place;
  final String uid;
  final num coins;
  const _Row(this.place, this.uid, this.coins);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance.collection('users').doc(uid).get(),
      builder: (context, s) {
        final d = s.data?.data() ?? {};
        final photo = '${d['photoUrl'] ?? ''}';
        return ListTile(
          dense: true,
          leading: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
                width: 24,
                child: Text('$place', style: const TextStyle(color: _cream))),
            CircleAvatar(
              radius: 18,
              foregroundImage:
                  photo.startsWith('http') ? NetworkImage(photo) : null,
              child: const Icon(Icons.person, size: 20),
            ),
          ]),
          title: Text('${d['name'] ?? 'User'}',
              style: const TextStyle(color: _cream, fontSize: 14)),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('coin.png', width: 14),
            const SizedBox(width: 4),
            Text('$coins',
                style: const TextStyle(color: _cream, fontSize: 13)),
          ]),
        );
      },
    );
  }
}
