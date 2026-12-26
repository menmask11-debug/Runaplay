import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'level_service.dart';
import 'package:image_picker/image_picker.dart';

const int kCreateFamilyCost = 1000000; // 10 lakh coins

const _dark = Color(0xFF0E1119);
const _ink = Color(0xFF33231B);
const _hint = Color(0xFF8E7D68);
const _cream = Color(0xFFFFE9C4);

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

// سب ناپ 720 چوڑی تصویر کے حساب سے ہیں
Widget _at(double s, double x, double y, double w, double h, Widget child) =>
    Positioned(
        left: x * s, top: y * s, width: w * s, height: h * s, child: child);

Widget _label720(String t, double size, Color color,
        {FontWeight w = FontWeight.w600}) =>
    Text(t,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: TextScaler.noScaling,
        style: TextStyle(color: color, fontSize: size, fontWeight: w));

/// تصویر والا ہیڈر، بیک بٹن کے ساتھ
Widget _header(BuildContext context, double s, String asset, double h) =>
    SizedBox(
      width: 720 * s,
      height: h * s,
      child: Stack(children: [
        Positioned.fill(child: Image.asset(asset, fit: BoxFit.fill)),
        _at(
            s,
            0,
            80,
            110,
            110,
            GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.pop(context))),
      ]),
    );

Widget _button(double width, double height, String text, double size,
        VoidCallback onTap,
        {Widget? child}) =>
    GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(height * 0.3),
          border: Border.all(color: const Color(0xFFD9C093)),
          gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFCE9C4), Color(0xFFE0C28C)]),
        ),
        child: child ?? _label720(text, size, _ink, w: FontWeight.w700),
      ),
    );

class _FamilyScreenState extends State<FamilyScreen> {
  // ہفتہ وار رینکنگ
  late final _stream = FirebaseFirestore.instance
      .collection('families')
      .orderBy('weeklyScore', descending: true)
      .limit(50)
      .snapshots();

  Widget _avatar(Map<String, dynamic> d, double size) {
    final v = '${d['avatar'] ?? ''}';
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: const Color(0xFF3C1E28),
      backgroundImage: v.isEmpty ? null : _avatarImage(v),
      child: v.isEmpty
          ? Icon(Icons.groups, color: _cream, size: size * 0.6)
          : null,
    );
  }

  String _score(Map<String, dynamic> d) =>
      formatScore((d['weeklyScore'] ?? 0) as num);

  Widget _podium(double s, List<Map<String, dynamic>> top) {
    // (DP کا مرکز x, y, پلیٹ کا left, نام کا y, سکور کا y)
    const spots = [
      (202.0, 250.0, 100.0, 353.0, 394.0),
      (519.0, 351.0, 418.0, 455.0, 495.0),
      (467.0, 592.0, 366.0, 696.0, 737.0),
    ];
    return SizedBox(
      width: 720 * s,
      height: 920 * s,
      child: Stack(children: [
        Positioned.fill(
            child: Image.asset('fam_podium.png', fit: BoxFit.fill)),
        for (var i = 0; i < top.length; i++) ...[
          _at(s, spots[i].$1 - 41, spots[i].$2 - 41, 82, 82,
              _avatar(top[i], 82 * s)),
          _at(
              s,
              spots[i].$3,
              spots[i].$4 - 20,
              202,
              40,
              Center(
                  child:
                      _label720('${top[i]['name'] ?? ''}', 23 * s, _ink))),
          _at(s, spots[i].$3, spots[i].$5 - 20, 202, 40,
              Center(child: _label720(_score(top[i]), 24 * s, _ink))),
        ],
      ]),
    );
  }

  Widget _row(double s, int rank, Map<String, dynamic> d) => Padding(
        padding: EdgeInsets.only(bottom: 12 * s),
        child: SizedBox(
          width: 720 * s,
          height: 146 * s,
          child: Stack(children: [
            Positioned.fill(
                child: Image.asset('fam_row.png', fit: BoxFit.fill)),
            _at(s, 36, 54, 48, 40,
                Center(child: _label720('$rank', 28 * s, _cream))),
            _at(s, 90, 36, 76, 76, _avatar(d, 76 * s)),
            Positioned(
              left: 188 * s,
              right: 120 * s,
              top: 0,
              bottom: 0,
              child: Row(children: [
                Expanded(
                    child: _label720('${d['name'] ?? ''}', 25 * s, _cream,
                        w: FontWeight.w500)),
                SizedBox(width: 10 * s),
                _label720(_score(d), 27 * s, _cream, w: FontWeight.w700),
              ]),
            ),
            _at(s, 613, 52, 44, 44, Image.asset('coin.png')),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.of(context).size.width / 720;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _dark,
        body: Column(children: [
          _header(context, s, 'fam_header.png', 192),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _stream,
              builder: (context, snap) {
                // صرف وہ فیملیز جن میں سینڈنگ ہوئی
                final list = (snap.data?.docs ?? [])
                    .map((d) => d.data())
                    .where((d) => ((d['weeklyScore'] ?? 0) as num) > 0)
                    .toList();
                return ListView(padding: EdgeInsets.zero, children: [
                  _podium(s, list.take(3).toList()),
                  SizedBox(height: 12 * s),
                  for (var i = 3; i < list.length; i++)
                    _row(s, i + 1, list[i]),
                  if (snap.hasData && list.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No families yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70)),
                    ),
                ]);
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 26 * s),
              child: _button(
                  225 * s,
                  86 * s,
                  'Create family',
                  28 * s,
                  () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const CreateFamilyScreen()))),
            ),
          ),
        ]),
      ),
    );
  }
}

/// \"Create Family\" ka poora page.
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

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(t,
            style: const TextStyle(
                color: _ink, fontSize: 15, fontWeight: FontWeight.w700)),
      );

  BoxDecoration get _box => BoxDecoration(
        color: const Color(0xFFFCFAF6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFB5A590)),
      );

  Widget _field(TextEditingController c, String hint, int max, int lines) =>
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          decoration: _box,
          child: TextField(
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
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, right: 18),
          child: Text('${c.text.characters.length}/$max',
              style: const TextStyle(color: _hint, fontSize: 12)),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.of(context).size.width / 720;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFFFEF9F4),
        body: Column(children: [
          _header(context, s, 'fam_create_header.png', 420),
          Expanded(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFF6EDD8), Color(0xFFFEF9F4)]),
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
                children: [
                  _title('Edit Cover'),
                  GestureDetector(
                    onTap: _busy ? null : _pickCover,
                    child: Container(
                      height: 128,
                      decoration: _box.copyWith(
                        image: _coverPath == null
                            ? null
                            : DecorationImage(
                                image: FileImage(File(_coverPath!)),
                                fit: BoxFit.cover),
                      ),
                      child: _coverPath == null
                          ? const Icon(Icons.add,
                              color: Color(0xFFD1B377), size: 26)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 28),
                  _title('Family Name'),
                  _field(_name, 'Create a name for your family', 20, 1),
                  const SizedBox(height: 20),
                  _title('Family Announcement'),
                  _field(
                      _notice, 'Input an announcement for your family', 100, 4),
                  const SizedBox(height: 40),
                  SafeArea(
                    top: false,
                    child: _button(
                      double.infinity,
                      43,
                      'Create with $kCreateFamilyCost coins',
                      14,
                      () {
                        if (_name.text.trim().isEmpty) {
                          _msg('Enter a family name');
                        } else {
                          _create();
                        }
                      },
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5, color: _ink))
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ]),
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
