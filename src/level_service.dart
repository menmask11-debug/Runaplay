import 'package:cloud_firestore/cloud_firestore.dart';

/// Level 1 ka EXP. Level n se pehle wale level se n * base EXP zyada mangta hai.
/// Wealth/Charm: Lv1 500K, Lv2 1.5m, Lv3 3m ... Game: Lv1 40m, Lv2 120m ...
const kLevelKinds = [
  ('wealth', 'wealthExp', 500000),
  ('charm', 'charmExp', 500000),
  ('game', 'gameExp', 40000000),
];
const int kMaxLevel = 50;

/// Level n tak pohanchne ke liye kul EXP.
int levelTotal(int n, int base) => base * n * (n + 1) ~/ 2;

int levelFor(int exp, int base) {
  var lv = 0;
  while (lv < kMaxLevel && exp >= levelTotal(lv + 1, base)) {
    lv++;
  }
  return lv;
}

/// 1 coin = 1 EXP. kind: 0 = Wealth, 1 = Charm, 2 = Game.
/// Nakam ho to kharidari ya gift par asar nahi padta.
Future<void> addExp(String uid, int kind, int amount) async {
  if (amount <= 0) return;
  final (_, field, base) = kLevelKinds[kind];
  final levelField = const ['level', 'charmLevel', 'gameLevel'][kind];
  final db = FirebaseFirestore.instance;
  final ref = db.collection('users').doc(uid);
  try {
    await db.runTransaction((tx) async {
      final d = (await tx.get(ref)).data();
      final exp = ((d?[field] ?? 0) as num).toInt() + amount;
      tx.set(ref, {field: exp, levelField: levelFor(exp, base)},
          SetOptions(merge: true));
    });
  } catch (_) {}
}
