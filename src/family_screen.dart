import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

const int kCreateFamilyCost = 1000000; // 10 lakh coins

const bool kUsePng = true; // PNG tayyar hon to true karein (aur pubspec mein family_*.png wapas lagayen)

const _gold = Color(0xFFE2B15C);

BoxDecoration _deco(String png,
    {double radius = 18, Color fill = const Color(0xFF2A1442), Gradient? gradient}) {
  if (kUsePng) {
    return BoxDecoration(
        image: DecorationImage(image: AssetImage(png), fit: BoxFit.fill));
  }
  return BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    color: gradient == null ? fill : null,
    gradient: gradient,
    border: Border.all(color: _gold, width: 1.5),
  );
}

String formatScore(num n) {
  if (n >= 1e9) return '${(n / 1e9).toStringAsFixed(2)}B';
  if (n >= 1e6) return '${(n / 1e6).toStringAsFixed(2)}M';
  if (n >= 1e3) return '${(n / 1e3).toStringAsFixed(2)}K';
  return n.toInt().toString();
}

/// Home ke "Family" tile aur Me tab ke "Family" option dono se yahi kholein:
/// Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilyScreen()));
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});
  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  bool weekly = true;

  Stream<QuerySnapshot<Map<String, dynamic>>> _stream() {
    return FirebaseFirestore.instance
        .collection('families')
        .orderBy(weekly ? 'weeklyScore' : 'monthlyScore', descending: true)
        .limit(50)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    final field = weekly ? 'weeklyScore' : 'monthlyScore';
    return Scaffold(
      body: Container(
        decoration: kUsePng
            ? const BoxDecoration(
                color: Color(0xFF1A0B2E),
                image: DecorationImage(
                    image: AssetImage('family_bg.png'), fit: BoxFit.cover))
            : const BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF3A1A5C), Color(0xFF1A0B2E)])),
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  _appBar(),
                  _tabs(),
                  Expanded(
                    child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: _stream(),
                      builder: (context, snap) {
                        if (!snap.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        // sirf wo families jinki score > 0 ho (jin mein sending hui)
                        final docs = snap.data!.docs
                            .where((d) => ((d.data()[field] ?? 0) as num) > 0)
                            .toList();
                        if (docs.isEmpty) {
                          return const Center(
                            child: Text('No families yet',
                                style: TextStyle(color: Colors.white70)),
                          );
                        }
                        final top = docs.take(3).toList();
                        final rest = docs.skip(3).toList();
                        return ListView(
                          padding: const EdgeInsets.only(bottom: 100),
                          children: [
                            _podium(top, field),
                            for (int i = 0; i < rest.length; i++)
                              _row(i + 4, rest[i].data(), field),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: _createButton(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _appBar() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          const Expanded(
            child: Center(
              child: Text('Family',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(width: 48),
        ]),
      );

  Widget _tabs() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      height: 60,
      decoration: _deco('family_tab_frame.png', radius: 30),
      child: Row(children: [
        _tab('Weekly List', weekly, () => setState(() => weekly = true)),
        _tab('Monthly List', !weekly, () => setState(() => weekly = false)),
      ]),
    );
  }

  Widget _tab(String t, bool sel, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            alignment: Alignment.center,
            decoration: sel
                ? _deco('family_tab_selected.png', radius: 22, gradient: const LinearGradient(colors: [Color(0xFFF3D38A), Color(0xFFC9973F)]))
                : null,
            child: Text(t,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: sel ? const Color(0xFF3A2400) : Colors.white)),
          ),
        ),
      );

  Widget _podium(List<QueryDocumentSnapshot<Map<String, dynamic>>> top, String field) {
    Widget slot(int rank, double w, double topPad) {
      if (top.length < rank) return SizedBox(width: w);
      final d = top[rank - 1].data();
      final h = w * 1.8;
      return Padding(
        padding: EdgeInsets.only(top: topPad),
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(alignment: Alignment.topCenter, children: [
            // avatar frame ke peeche
            Positioned(
              top: h * 0.36 - w * 0.25,
              child: CircleAvatar(
                radius: w * 0.25,
                backgroundImage:
                    (d['avatar'] ?? '') != '' ? NetworkImage(d['avatar']) : null,
                child: (d['avatar'] ?? '') == '' ? const Icon(Icons.groups) : null,
              ),
            ),
            // poora badge PNG (TOP text, wings, plate) upar
            Positioned.fill(
              child: kUsePng
                  ? Image.asset('family_top$rank.png', fit: BoxFit.fill)
                  : Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: Colors.black26,
                        border: Border.all(
                            color: rank == 1
                                ? const Color(0xFFD4A017)
                                : rank == 2
                                    ? const Color(0xFF4A90E2)
                                    : const Color(0xFFB87333),
                            width: 2.5),
                      ),
                      alignment: Alignment.topCenter,
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('TOP$rank',
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
            ),
            Positioned(
              bottom: h * 0.2,
              left: 8,
              right: 8,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(d['name'] ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13)),
                Text(formatScore((d[field] ?? 0) as num),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
          ]),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [slot(2, 115, 40), slot(1, 135, 0), slot(3, 115, 50)],
      ),
    );
  }

  Widget _row(int rank, Map<String, dynamic> d, String field) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      height: 84,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
      decoration: _deco('family_row_frame.png'),
      child: Row(children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: _deco('family_rank_box.png', radius: 8),
          child: Text('$rank', style: const TextStyle(color: Colors.white)),
        ),
        const SizedBox(width: 12),
        CircleAvatar(
          radius: 26,
          backgroundImage:
              (d['avatar'] ?? '') != '' ? NetworkImage(d['avatar']) : null,
          child: (d['avatar'] ?? '') == '' ? const Icon(Icons.groups) : null,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(d['name'] ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 17)),
        ),
        Text(formatScore((d[field] ?? 0) as num),
            style: const TextStyle(
                color: Color(0xFFF3D38A),
                fontSize: 18,
                fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Widget _createButton() => GestureDetector(
        onTap: _onCreate,
        child: Container(
          height: 64,
          alignment: Alignment.center,
          decoration: _deco('family_create_btn.png', radius: 32, gradient: const LinearGradient(colors: [Color(0xFFF0589B), Color(0xFFEE8A3A)])),
          child: const Text('Create family',
              style: TextStyle(
                  color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
        ),
      );

  Future<void> _onCreate() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Create family'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: ctrl,
              decoration: const InputDecoration(hintText: 'Family name')),
          const SizedBox(height: 12),
          Text('Cost: ${formatScore(kCreateFamilyCost)} coins'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, ctrl.text.trim()),
              child: const Text('Create')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    final uid = FirebaseAuth.instance.currentUser!.uid;
    final db = FirebaseFirestore.instance;
    final userRef = db.collection('users').doc(uid);
    final famRef = db.collection('families').doc();

    try {
      await db.runTransaction((tx) async {
        final u = await tx.get(userRef);
        final coins = ((u.data()?['coins'] ?? 0) as num).toInt();
        if (u.data()?['familyId'] != null) throw 'Aap pehle se family mein hain';
        if (coins < kCreateFamilyCost) throw 'Coins kaafi nahi hain';
        tx.update(userRef, {
          'coins': coins - kCreateFamilyCost,
          'familyId': famRef.id,
        });
        tx.set(famRef, {
          'name': name,
          'ownerId': uid,
          'avatar': '',
          'weeklyScore': 0,
          'monthlyScore': 0,
          'memberCount': 1,
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.set(famRef.collection('members').doc(uid),
            {'role': 'owner', 'joinedAt': FieldValue.serverTimestamp()});
      });
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Family created!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }
}

/* ---------------------------------------------------------------
 Score update (jab room mein gift/sending ho) — sender ki family mein add karein:

 final fam = (await db.collection('users').doc(senderId).get()).data()?['familyId'];
 if (fam != null) {
   db.collection('families').doc(fam).update({
     'weeklyScore': FieldValue.increment(giftCoins),
     'monthlyScore': FieldValue.increment(giftCoins),
   });
 }
 Weekly/monthly reset ke liye Cloud Function (scheduled) se scores 0 karein.
--------------------------------------------------------------- */
