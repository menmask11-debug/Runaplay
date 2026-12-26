import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'level_service.dart';
import 'package:image_picker/image_picker.dart';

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
/// فیملی کی تصویر: عام لنک یا data:image دونوں
ImageProvider _avatarImage(String v) => v.startsWith('data:')
    ? MemoryImage(base64Decode(v.substring(v.indexOf(',') + 1)))
    : NetworkImage(v) as ImageProvider;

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
                ? _deco('family_tab_selected.png', radius: 22, gradient: const LinearGradient(colors: [Color(0xFFF3D38A), Color(0xFF35BE4C)]))
                : null,
            child: Text(t,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: sel ? const Color(0xFF003509) : Colors.white)),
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
                    (d['avatar'] ?? '') != '' ? _avatarImage('${d['avatar']}') : null,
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
                                ? const Color(0xFF15C332)
                                : rank == 2
                                    ? const Color(0xFF4A90E2)
                                    : const Color(0xFF2FA943),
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
              (d['avatar'] ?? '') != '' ? _avatarImage('${d['avatar']}') : null,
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

  void _onCreate() {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => const CreateFamilyScreen()));
  }
}

const _ink = Color(0xFF4A2A55);
const _hint = Color(0xFF8C7F99);

/// "Create Family" ka poora page.
class CreateFamilyScreen extends StatefulWidget {
  const CreateFamilyScreen({super.key});
  @override
  State<CreateFamilyScreen> createState() => _CreateFamilyScreenState();
}

class _CreateFamilyScreenState extends State<CreateFamilyScreen> {
  final _name = TextEditingController();
  final _notice = TextEditingController();
  String? _coverPath;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _notice.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    final x = await ImagePicker().pickImage(
        source: ImageSource.gallery, maxWidth: 400, maxHeight: 400, imageQuality: 60);
    if (x != null && mounted) setState(() => _coverPath = x.path);
  }

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() => _busy = true);

    final uid = FirebaseAuth.instance.currentUser!.uid;
    final db = FirebaseFirestore.instance;
    final userRef = db.collection('users').doc(uid);
    final famRef = db.collection('families').doc();

    void check(Map<String, dynamic>? u) {
      if (u?['familyId'] != null) throw 'Aap pehle se family mein hain';
      if (((u?['coins'] ?? 0) as num) < kCreateFamilyCost) {
        throw 'Insufficient balance';
      }
    }

    try {
      // upload se pehle check, taake bekaar upload na ho
      check((await userRef.get()).data());

      // تصویر Firebase Storage کے بجائے چھوٹی کر کے Firestore میں محفوظ
      var avatar = '';
      if (_coverPath != null) {
        final bytes = await File(_coverPath!).readAsBytes();
        if (bytes.length > 600 * 1024) {
          throw 'تصویر بہت بڑی ہے، کوئی اور تصویر چنیں';
        }
        avatar = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      }

      await db.runTransaction((tx) async {
        final u = await tx.get(userRef);
        check(u.data());
        final coins = ((u.data()?['coins'] ?? 0) as num).toInt();
        tx.update(userRef, {
          'coins': coins - kCreateFamilyCost,
          'familyId': famRef.id,
        });
        tx.set(famRef, {
          'name': name,
          'announcement': _notice.text.trim(),
          'ownerId': uid,
          'avatar': avatar,
          'weeklyScore': 0,
          'monthlyScore': 0,
          'memberCount': 1,
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.set(famRef.collection('members').doc(uid),
            {'role': 'owner', 'joinedAt': FieldValue.serverTimestamp()});
      });
      await addExp(uid, 0, kCreateFamilyCost);
      if (!mounted) return;
      _msg('Family created!');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _msg('$e');
      }
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(t,
            style: const TextStyle(
                color: _ink, fontSize: 15, fontWeight: FontWeight.w600)),
      );

  Widget _field(TextEditingController c, String hint, int max, int lines) =>
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          TextField(
            controller: c,
            maxLength: max,
            minLines: lines,
            maxLines: lines,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(color: _ink, fontSize: 14),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: _hint, fontSize: 14),
              counterText: '',
              isCollapsed: true,
              border: InputBorder.none,
            ),
          ),
          Text('${c.text.characters.length}/$max',
              style: const TextStyle(color: _ink, fontSize: 12)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final ready = _name.text.trim().isNotEmpty;
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.15, 0.4, 1],
              colors: [
                Color(0xFF8A4FFF),
                Color(0xFFF2CEFD),
                Color(0xFFFEF6FD),
                Color(0xFFFEF6FD)
              ]),
        ),
        child: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 52,
              child: Stack(alignment: Alignment.center, children: [
                const Text('Create Family',
                    style: TextStyle(
                        color: _ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w600)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: _ink),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
                children: [
                  Center(
                    child: GestureDetector(
                      onTap: _busy ? null : _pickCover,
                      child: Column(children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: const Color(0x1A8A5AA8),
                            borderRadius: BorderRadius.circular(20),
                            image: _coverPath == null
                                ? null
                                : DecorationImage(
                                    image: FileImage(File(_coverPath!)),
                                    fit: BoxFit.cover),
                          ),
                          child: _coverPath == null
                              ? const Icon(Icons.add, color: _hint, size: 36)
                              : null,
                        ),
                        const SizedBox(height: 8),
                        const Text('Edit Cover',
                            style: TextStyle(
                                color: _ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _label('Family Name'),
                  _field(_name, 'Create a name for your family', 20, 2),
                  const SizedBox(height: 28),
                  _label('Family Announcement'),
                  _field(_notice, 'Input an announcement for your family', 100, 7),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
              child: GestureDetector(
                onTap: _create,
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(25),
                    gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: ready
                            ? const [Color(0xFFC9A2FF), Color(0xFF8A4FFF)]
                            : const [Color(0xFFBDBDBD), Color(0xFF858585)]),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Colors.white))
                      : Text('Create With $kCreateFamilyCost Coins',
                          style: TextStyle(
                              color: ready ? Colors.white : _ink,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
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
