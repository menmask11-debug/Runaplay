import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'equipped_frame.dart';
import 'family_screen.dart';
import 'friends.dart';
import 'inventory_service.dart';
import 'level_pill.dart';
import 'profile_screen.dart';
import 'rainbow_text.dart';
import 'role_tags.dart';
import 'social.dart';
import 'social_stats.dart';

// Pehla tap   -> showUserCard(context, uid)  (chota card)
// Card par tap -> UserFullProfilePage        (poora profile)
// uid = users/{uid} document ka id.

/// [onMention] / [onGift] room se aate hain. [extra] "..." menu ke fazool
/// option hain (masalan apni seat par Leave the Mic / Mute).
void showUserCard(
  BuildContext context,
  String uid, {
  void Function(String name)? onMention,
  void Function(String name)? onGift,
  Map<String, VoidCallback> extra = const {},
}) {
  recordVisit(uid);
  if (uid.isEmpty) return;
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => UserCardSheet(
        uid: uid, onMention: onMention, onGift: onGift, extra: extra),
  );
}

const Map<String, String> _flags = {
  'Pakistan': '🇵🇰',
  'India': '🇮🇳',
  'Bangladesh': '🇧🇩',
  'Philippines': '🇵🇭',
  'Myanmar': '🇲🇲',
  'Saudi Arabia': '🇸🇦',
  'Indonesia': '🇮🇩',
  'United Arab Emirates': '🇦🇪',
  'Qatar': '🇶🇦',
  'Kuwait': '🇰🇼',
  'Oman': '🇴🇲',
  'Nepal': '🇳🇵',
  'Sri Lanka': '🇱🇰',
  'Afghanistan': '🇦🇫',
  'Malaysia': '🇲🇾',
  'Egypt': '🇪🇬',
  'Turkey': '🇹🇷',
};

bool _vip9Page(Map<String, dynamic> d) =>
    equippedImage(d, 'profile_page') != null &&
    (d['equipped']['profile_page'] as Map)['id'] == 'vip9_profile';

const _purple = Color(0xFF720D9E);
const _pink = Color(0xFFD63AB4);
const _gold = Color(0xFFE8B64C);

VipTier? _tierOf(Map<String, dynamic> d) {
  bool on(String k) {
    final v = d[k];
    return v is Timestamp && v.toDate().isAfter(DateTime.now());
  }

  int lv(String k) => ((d[k] ?? 1) as num).toInt().clamp(1, 10).toInt();

  if (on('svipUntil')) return VipTier(lv('svipLevel'), true);
  if (on('vipUntil')) return VipTier(lv('vipLevel'), false);
  return null;
}

/// بیگ والا فریم پہلے، ورنہ VIP فریم، ورنہ سادہ اوتار۔
Widget _framed(
    Map<String, dynamic> d, VipTier? tier, double size, Widget avatar) {
  final f = frameUrlFrom(d);
  if (f != null) return EquippedFrame(size: size, frameUrl: f, child: avatar);
  if (tier != null) return VipFrame(size: size, tier: tier, child: avatar);
  return avatar;
}

String _s(Map<String, dynamic> d, String k) => ((d[k] ?? '') as String).trim();

int _n(Map<String, dynamic> d, String k) => ((d[k] ?? 0) as num).toInt();

Widget _avatar(String photo, String name, double radius) {
  final has = photo.isNotEmpty;
  return CircleAvatar(
    radius: radius,
    backgroundColor: _purple,
    backgroundImage: has ? NetworkImage(photo) : null,
    child: has
        ? null
        : Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
            style: TextStyle(fontSize: radius * 0.9, color: Colors.white)),
  );
}

Widget _chip(String text, Color bg, Color fg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(text,
          style: TextStyle(
              color: fg, fontSize: 12, fontWeight: FontWeight.bold)),
    );

// Level field names apne Firestore ke mutabiq badal lein.
List<Widget> _chips(Map<String, dynamic> d) {
  final country = _s(d, 'country');
  final tier = _tierOf(d);
  return [
    if (isSpecialId(d['displayId']) || _tierOf(d) != null)
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1B2F),
          borderRadius: BorderRadius.circular(12),
        ),
        child: RainbowText(
          'ID ${d['displayId']}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
      )
    else
      _chip('ID ${d['displayId'] ?? '...'}', Colors.blue, Colors.white),
    if (country.isNotEmpty)
      _chip('${_flags[country] ?? '🌍'} $country', const Color(0xFFF6F0E7),
          const Color(0xFF0B7F1E)),
    if (tier != null) _chip(tier.label, tier.mid, tier.accent),
    // تین لیول کی نئی گولیاں (تصویر والی): ہیرا، دل، گیم پیڈ
    LevelPill(kind: LevelKind.gem, level: _n(d, 'level')),
    LevelPill(kind: LevelKind.heart, level: _n(d, 'charmLevel')),
    LevelPill(kind: LevelKind.game, level: _n(d, 'gameLevel')),
    ...roleTags(d),
  ];
}

Widget _stats(Map<String, dynamic> d, Color numColor, Color labelColor) {
  Widget one(String key, String label) => Column(children: [
        Text('${_n(d, key)}',
            style: TextStyle(
                fontSize: 22, fontWeight: FontWeight.bold, color: numColor)),
        Text(label, style: TextStyle(color: labelColor)),
      ]);

  return Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
    one('following', 'Following'),
    one('visitors', 'Visitors'),
    one('followers', 'Followers'),
  ]);
}

void _soonText(BuildContext context, String text) {
  showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(content: Text(text)),
  );
}

// ---------------------------------------------------------------------------
// 1) CHOTA PROFILE CARD
// ---------------------------------------------------------------------------
int? _ageOf(dynamic birthday) {
  final b = DateTime.tryParse('${birthday ?? ''}');
  if (b == null) return null;
  final now = DateTime.now();
  var age = now.year - b.year;
  if (now.month < b.month || (now.month == b.month && now.day < b.day)) age--;
  return age < 0 ? null : age;
}

class UserCardSheet extends StatelessWidget {
  final String uid;
  final void Function(String name)? onMention;
  final void Function(String name)? onGift;
  final Map<String, VoidCallback> extra;
  const UserCardSheet({
    super.key,
    required this.uid,
    this.onMention,
    this.onGift,
    this.extra = const {},
  });

  // Avatar card se itna bahar (upar) nikalta hai
  static const double _lift = 56;

  void _openFull(BuildContext context) {
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute(builder: (_) => UserFullProfilePage(uid: uid)));
  }

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseFirestore.instance.collection('users').doc(uid);
    final isMe = FirebaseAuth.instance.currentUser?.uid == uid;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref.snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return Container(
            height: 260,
            color: Colors.white,
            alignment: Alignment.center,
            child: snap.hasError
                ? const Text('Profile load nahi hua',
                    style: TextStyle(color: Colors.black54))
                : const CircularProgressIndicator(),
          );
        }
        final d = snap.data!.data() ?? {};
        final name = _s(d, 'name').isEmpty ? 'User' : _s(d, 'name');
        final avatar = _avatar(_s(d, 'photoUrl'), name, 46);

        final tier = _tierOf(d);
        // بیگ سے VIP9 پروفائل لگا ہو تو یہ کارڈ کھلے
        if (_vip9Page(d)) {
          return _vip9Card(context, d, name, avatar, tier, isMe);
        }
        final Widget card = SingleChildScrollView(
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Container(
                width: double.infinity,
                margin: EdgeInsets.only(top: tier == null ? _lift : 0),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFF9B8), Colors.white, Colors.white],
                    stops: [0, 0.3, 1],
                  ),
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(36)),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _topRow(context),
                        if (tier == null) ...[
                          const SizedBox(height: 26),
                          _nameRow(d, name),
                          const SizedBox(height: 4),
                          _idRow(context, d),
                        ] else
                          Row(children: [
                            GestureDetector(
                              onTap: () => _openFull(context),
                              child: _framed(d, tier, 92, avatar),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _nameRow(d, name, MainAxisAlignment.start),
                                  const SizedBox(height: 4),
                                  _idRow(context, d, MainAxisAlignment.start),
                                ],
                              ),
                            ),
                          ]),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 6,
                          children: [
                            for (final (kind, field) in const [
                              (LevelKind.gem, 'level'),
                              (LevelKind.heart, 'charmLevel'),
                              (LevelKind.game, 'gameLevel'),
                            ])
                              LevelPill(
                                  kind: kind,
                                  level: _n(d, field),
                                  height: 23,
                                  prefix: ''),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: _tagRow(d),
                        ),
                        const SizedBox(height: 14),
                        Row(children: [
                          Expanded(
                            child: _box(
                              'Gifts',
                              const Color(0xFF0D4F5C),
                              const [Color(0xFF9BE8F7), Color(0xFFE9FBFE)],
                              _giftSlots(d),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _box(
                              'Badge',
                              const Color(0xFF2E1065),
                              const [Color(0xFFCB9DFF), Color(0xFFF6EDFF)],
                              _badgeSlots(d),
                            ),
                          ),
                        ]),
                        ...[
                          const SizedBox(height: 22),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _action(
                                  'pf_follow.png',
                                  'Follow',
                                  () => isMe
                                      ? _soonText(context,
                                          'Ye aap ki apni profile hai')
                                      : toggleFollow(context, uid)),
                              _action('pf_mention.png', 'Mention', () {
                                Navigator.pop(context);
                                if (onMention != null) onMention!(name);
                              }),
                              _action('pf_gift.png', 'Gift', () {
                                Navigator.pop(context);
                                if (onGift != null) onGift!(name);
                              }),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              // Avatar (frame ke saath). Tap = poora profile
              if (tier == null) GestureDetector(
                onTap: () => _openFull(context),
                child: SizedBox(
                  height: _lift * 2,
                  child: Center(child: _framed(d, _tierOf(d), 92, avatar)),
                ),
              ),
            ],
          ),
        );
        if (tier == null) return card;
        const palettes = [
          [Color(0xFF0E7C86), Color(0xFFE8B64C), Color(0xFF0B3D5C)],
          [Color(0xFF1746A2), Color(0xFFE8B64C), Color(0xFF0A1B4D)],
          [Color(0xFF720D9E), Color(0xFFFFD86B), Color(0xFF2B0640)],
          [Color(0xFF9E0D2E), Color(0xFFFFD86B), Color(0xFF3D0010)],
        ];
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: palettes[tier.level % palettes.length],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
            border: Border.all(color: _gold, width: 3),
          ),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${tier.svip ? 'SVIP' : 'VIP'}${tier.level}',
                  style: const TextStyle(
                      color: Color(0xFFFFE9A8),
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic)),
              Flexible(child: card),
            ],
          ),
        );
      },
    );
  }

  Widget _vip9Card(BuildContext context, Map<String, dynamic> d, String name,
      Widget avatar, VipTier? tier, bool isMe) {
    const white = TextStyle(color: Colors.white, fontWeight: FontWeight.bold);
    Widget btn(IconData icon, String label, VoidCallback onTap) => TextButton.icon(
          onPressed: onTap,
          icon: Icon(icon, color: _gold, size: 18),
          label: Text(label, style: white),
        );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: AspectRatio(
          aspectRatio: 400 / 520,
          child: LayoutBuilder(builder: (context, c) {
            return Stack(children: [
              Positioned.fill(
                  child: Image.network(equippedImage(d, 'profile_page')!,
                      fit: BoxFit.fill)),
              Positioned(
                top: c.maxHeight * 0.33,
                bottom: c.maxHeight * 0.05,
                left: c.maxWidth * 0.13,
                right: c.maxWidth * 0.13,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: 300,
                    child: Column(children: [
                      GestureDetector(
                        onTap: () => _openFull(context),
                        child: _framed(d, tier, 80, avatar),
                      ),
                      Text(name, style: white.copyWith(fontSize: 20)),
                      GestureDetector(
                        onTap: () {
                          Clipboard.setData(
                              ClipboardData(text: '${d['displayId'] ?? ''}'));
                          _soonText(context, 'ID copied');
                        },
                        child: Text('ID : ${d['displayId'] ?? '...'}',
                            style: white),
                      ),
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, children: [
                        for (final (kind, field) in const [
                          (LevelKind.gem, 'level'),
                          (LevelKind.heart, 'charmLevel'),
                          (LevelKind.game, 'gameLevel'),
                        ])
                          LevelPill(
                              kind: kind,
                              level: _n(d, field),
                              height: 23,
                              prefix: ''),
                      ]),
                      const SizedBox(height: 6),
                      Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 6,
                          children: _tagRow(d)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          btn(
                              Icons.person_add,
                              'Follow',
                              () => isMe
                                  ? _soonText(
                                      context, 'Ye aap ki apni profile hai')
                                  : toggleFollow(context, uid)),
                          btn(Icons.alternate_email, 'Mention', () {
                            Navigator.pop(context);
                            onMention?.call(name);
                          }),
                          btn(Icons.card_giftcard, 'Gift', () {
                            Navigator.pop(context);
                            onGift?.call(name);
                          }),
                        ],
                      ),
                      Wrap(children: [
                        for (final e in extra.entries)
                          btn(Icons.mic, e.key, () {
                            Navigator.pop(context);
                            e.value();
                          }),
                      ]),
                    ]),
                  ),
                ),
              ),
            ]);
          }),
        ),
      ),
    );
  }

  Widget _topRow(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          PopupMenuButton<String>(
            // screenshot jaise teen gol daire
            icon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black87, width: 1.6),
                    ),
                  ),
              ],
            ),
            onSelected: (v) {
              if (v == 'Full profile') {
                _openFull(context);
              } else {
                Navigator.pop(context);
                extra[v]?.call();
              }
            },
            itemBuilder: (_) => [
              for (final label in ['Full profile', ...extra.keys])
                PopupMenuItem(value: label, child: Text(label)),
            ],
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.highlight_off, color: Colors.black87),
          ),
        ],
      );

  // Role ke tags, aur beech mein family ka gulabi naam
  List<Widget> _tagRow(Map<String, dynamic> d) {
    final tags = roleTags(d);
    // VIP9 کا چلتا ہوا ٹیگ (بیج)، مدت ختم ہو تو خود ہٹ جائے
    final tier = _tierOf(d);
    final badge = equippedImage(d, 'vip_tag');
    if (tier != null && !tier.svip && tier.level == 9 && badge != null) {
      tags.insert(0, Image.network(badge, height: 44));
    }
    final familyId = '${d['familyId'] ?? ''}';
    if (familyId.isEmpty) return tags;
    final chip = FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future:
          FirebaseFirestore.instance.collection('families').doc(familyId).get(),
      builder: (context, s) {
        final name = '${s.data?.data()?['name'] ?? ''}';
        if (name.isEmpty) return const SizedBox.shrink();
        return _chip(name, const Color(0xFFFFDAD6), const Color(0xFF6D2E2E));
      },
    );
    return [...tags]..insert(tags.isEmpty ? 0 : 1, chip);
  }

  Widget _nameRow(Map<String, dynamic> d, String name,
      [MainAxisAlignment align = MainAxisAlignment.center]) {
    final country = _s(d, 'country');
    final female = _s(d, 'gender') == 'Female';
    final age = _ageOf(d['birthday']);
    return Row(
      mainAxisAlignment: align,
      children: [
        Flexible(
          child: RainbowText(
            name,
            enabled: isSpecialId(d['displayId']) || _tierOf(d) != null,
            style: const TextStyle(
                fontSize: 20, fontWeight: FontWeight.bold, color: _purple),
          ),
        ),
        if (country.isNotEmpty) ...[
          const SizedBox(width: 6),
          Text(_flags[country] ?? '🌍', style: const TextStyle(fontSize: 18)),
        ],
        if (_s(d, 'gender').isNotEmpty) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color:
                  female ? const Color(0xFFFF77B7) : const Color(0xFF4AA3FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              Icon(female ? Icons.female : Icons.male,
                  size: 15, color: Colors.white),
              if (age != null)
                Text(' $age',
                    style: const TextStyle(color: Colors.white, fontSize: 13)),
            ]),
          ),
        ],
      ],
    );
  }

  Widget _idRow(BuildContext context, Map<String, dynamic> d,
      [MainAxisAlignment align = MainAxisAlignment.center]) {
    final id = '${d['displayId'] ?? '...'}';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Clipboard.setData(ClipboardData(text: id));
        _soonText(context, 'ID copied');
      },
      child: Row(
        mainAxisAlignment: align,
        children: [
          RainbowText('ID : $id',
              enabled: isSpecialId(d['displayId']) || _tierOf(d) != null,
              style: const TextStyle(
                  color: _purple, fontWeight: FontWeight.bold)),
          const SizedBox(width: 6),
          const Icon(Icons.copy, size: 15, color: Colors.black54),
        ],
      ),
    );
  }

  Widget _box(
          String title, Color fg, List<Color> colors, List<Widget> slots) =>
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: TextStyle(
                    color: fg,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    fontStyle: FontStyle.italic)),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: slots,
            ),
            const SizedBox(height: 10),
          ],
        ),
      );

  Widget _slot([Widget? child]) => Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        color: const Color(0x14000000),
        child: child,
      );

  // Aakhri 3 mile hue gift. List mein gift doc ki id ya emoji hota hai.
  List<Widget> _giftSlots(Map<String, dynamic> d) {
    final all = [for (final g in (d['receivedGifts'] as List?) ?? []) '$g'];
    final last = all.reversed.take(3).toList();
    return [
      for (var i = 0; i < 3; i++)
        _slot(i < last.length ? _gift(last[i]) : null),
    ];
  }

  Widget _gift(String key) {
    // emoji wale purane gift
    if (key.runes.length <= 4) {
      return Text(key, style: const TextStyle(fontSize: 26));
    }
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance.collection('gifts').doc(key).get(),
      builder: (context, s) {
        final m = s.data?.data() ?? {};
        return _picture('${m['imageUrl'] ?? m['image'] ?? ''}');
      },
    );
  }

  List<Widget> _badgeSlots(Map<String, dynamic> d) {
    // sab se naye badge pehle
    final all = [for (final b in (d['badges'] as List?) ?? []) '$b']
        .reversed
        .toList();
    return [
      for (var i = 0; i < 3; i++)
        _slot(i < all.length ? _picture(all[i]) : null),
    ];
  }

  Widget _picture(String url) {
    if (url.isEmpty) return const Text('🎁', style: TextStyle(fontSize: 26));
    Widget none(BuildContext c, Object e, StackTrace? s) => const SizedBox();
    if (url.startsWith('data:')) {
      return Image.memory(base64Decode(url.substring(url.indexOf(',') + 1)),
          gaplessPlayback: true, errorBuilder: none);
    }
    return Image.network(url, errorBuilder: none);
  }

  Widget _action(String asset, String label, VoidCallback onTap) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Image.asset(asset, width: 40, height: 40),
        ),
      );
}

// ---------------------------------------------------------------------------
// 2) POORA PROFILE PAGE
// ---------------------------------------------------------------------------
const _brown = Color(0xFF613003);
const _paper = Color(0xFFFEFBE0);
const _text = Color(0xFF1E1A14);

class UserFullProfilePage extends StatefulWidget {
  final String uid;
  const UserFullProfilePage({super.key, required this.uid});

  @override
  State<UserFullProfilePage> createState() => _UserFullProfilePageState();
}

class _UserFullProfilePageState extends State<UserFullProfilePage> {
  int _tab = 0; // 0 Profile, 1 Relationship
  final _scroll = ScrollController();
  final _db = FirebaseFirestore.instance;
  late final _userStream = _db.collection('users').doc(widget.uid).snapshots();
  late final _bagStream = InventoryService.bagItems(widget.uid);
  final Map<String, Future<DocumentSnapshot<Map<String, dynamic>>>> _docs = {};

  // ایک ہی دستاویز بار بار نہ منگوائیں
  Future<DocumentSnapshot<Map<String, dynamic>>> _doc(String col, String id) =>
      _docs.putIfAbsent(
          '$col/$id', () => _db.collection(col).doc(id).get());

  @override
  void initState() {
    super.initState();
    recordVisit(widget.uid);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMe = FirebaseAuth.instance.currentUser?.uid == widget.uid;

    return Theme(
      data: ThemeData.light(useMaterial3: true),
      child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _userStream,
        builder: (context, snap) {
          if (!snap.hasData) {
            return Scaffold(
                appBar: AppBar(),
                body: Center(
                    child: snap.hasError
                        ? const Text('Profile load nahi hua')
                        : const CircularProgressIndicator()));
          }
          final d = snap.data!.data() ?? {};
          final name = _s(d, 'name').isEmpty ? 'User' : _s(d, 'name');
          final photo = _s(d, 'photoUrl');
          final tier = _tierOf(d);
          final frame = frameUrlFrom(d);
          final country = _s(d, 'country');
          final gender = _s(d, 'gender');
          final age = _ageOf(d['birthday']);
          final special = isSpecialId(d['displayId']) || tier != null;
          final id = '${d['displayId'] ?? '...'}';
          const top = 259.0; // cream card yahan se shuru

          return Scaffold(
            backgroundColor: _paper,
            bottomNavigationBar: isMe ? null : _bottomBar(),
            body: Stack(children: [
              SingleChildScrollView(
                controller: _scroll,
                child: Stack(children: [
                  SizedBox(
                    height: top + 40,
                    width: double.infinity,
                    child: photo.isNotEmpty
                        ? Image.network(photo,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _letter(name))
                        : _letter(name),
                  ),
                  Container(
                    width: double.infinity,
                    constraints: BoxConstraints(
                        minHeight: MediaQuery.of(context).size.height - top),
                    margin: const EdgeInsets.only(top: top),
                    padding: const EdgeInsets.fromLTRB(1.5, 2, 1.5, 0),
                    decoration: const BoxDecoration(
                      color: Color(0xFFA87B12), // sunehri kinara
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(32)),
                    ),
                    child: Container(
                      decoration: const BoxDecoration(
                        color: _paper,
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(31)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(26, 66, 26, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Flexible(
                                    child: RainbowText(name,
                                        enabled: special,
                                        style: const TextStyle(
                                            fontSize: 21,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.black)),
                                  ),
                                  if (country.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    Text(_flags[country] ?? '🌍',
                                        style: const TextStyle(fontSize: 21)),
                                  ],
                                ]),
                                const SizedBox(height: 4),
                                Row(children: [
                                  GestureDetector(
                                    onTap: () {
                                      Clipboard.setData(
                                          ClipboardData(text: id));
                                      _soonText(context, 'ID copied');
                                    },
                                    child: RainbowText('ID:$id',
                                        enabled: special,
                                        style: const TextStyle(
                                            fontSize: 13, color: Colors.grey)),
                                  ),
                                  if (gender.isNotEmpty) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: gender == 'Female'
                                            ? const Color(0xFFFF77B7)
                                            : const Color(0xFF4A95EE),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                          age == null ? gender : '$gender $age',
                                          style: const TextStyle(
                                              fontSize: 10,
                                              color: Colors.white)),
                                    ),
                                  ],
                                ]),
                                const SizedBox(height: 18),
                                ProfileStats(uid: widget.uid),
                                const SizedBox(height: 18),
                                Wrap(spacing: 8, runSpacing: 6, children: [
                                  ...roleTags(d),
                                  if (tier != null)
                                    _chip(tier.label, tier.mid, tier.accent),
                                  LevelPill(
                                      kind: LevelKind.gem,
                                      level: _n(d, 'level')),
                                  LevelPill(
                                      kind: LevelKind.heart,
                                      level: _n(d, 'charmLevel')),
                                  LevelPill(
                                      kind: LevelKind.game,
                                      level: _n(d, 'gameLevel')),
                                ]),
                              ],
                            ),
                          ),
                          Container(height: 12, color: const Color(0xFFF1EDC9)),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(children: [
                              Expanded(child: _tabButton(0, 'Profile')),
                              Expanded(child: _tabButton(1, 'Relationship')),
                            ]),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                            child: _tab == 0
                                ? _profileTab(d)
                                : _relationTab(d, photo, name),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (equippedImage(d, 'profile_page') != null && !_vip9Page(d))
                    Positioned(
                      left: 8,
                      right: 8,
                      top: top - 34,
                      child: IgnorePointer(
                        child: Image.network(
                          equippedImage(d, 'profile_page')!,
                          fit: BoxFit.fitWidth,
                          errorBuilder: (_, __, ___) => const SizedBox(),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 16,
                    top: top - 56,
                    child: frame != null || tier != null
                        ? _framed(d, tier, 96, _avatar(photo, name, 48))
                        : CircleAvatar(
                            radius: 51,
                            backgroundColor: Colors.white,
                            child: _avatar(photo, name, 49)),
                  ),
                ]),
              ),
              _topBar(d, isMe, name, photo, country),
            ]),
          );
        },
      ),
    );
  }

  // اوپر والی پٹی: سکرول کرنے پر بھوری ہو جاتی ہے
  Widget _topBar(Map<String, dynamic> d, bool isMe, String name, String photo,
          String country) =>
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        child: AnimatedBuilder(
          animation: _scroll,
          builder: (context, child) {
            final t = _scroll.hasClients
                ? (_scroll.offset / 160).clamp(0.0, 1.0)
                : 0.0;
            return ColoredBox(color: _brown.withOpacity(t), child: child);
          },
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: 52,
              child: Row(children: [
                const BackButton(color: Colors.white),
                const Spacer(),
                if (isMe)
                  IconButton(
                    icon: const Icon(Icons.edit_note, color: Colors.white),
                    onPressed: () =>
                        Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => EditProfilePage(
                        name: name,
                        photoUrl: photo,
                        country: country,
                        countryLocked: d['countryChanged'] == true,
                      ),
                    )),
                  )
                else
                  IconButton(
                    icon: const Icon(Icons.more_horiz, color: Colors.white),
                    onPressed: () => showUserMenu(context, widget.uid),
                  ),
              ]),
            ),
          ),
        ),
      );

  Widget _bottomBar() {
    Widget button(
            {required Widget child,
            required VoidCallback onTap,
            required List<Color> colors,
            required Color fg}) =>
        Expanded(
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(colors: colors),
              ),
              child: DefaultTextStyle(
                style: TextStyle(
                    color: fg, fontSize: 14, fontWeight: FontWeight.w700),
                child: IconTheme(
                    data: IconThemeData(color: fg, size: 20), child: child),
              ),
            ),
          ),
        );

    return Container(
      color: const Color(0xFFFEFDF6),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
          child: Row(children: [
            FriendState(
              uid: widget.uid,
              builder: (context, state) => button(
                colors: const [_brown, _brown],
                fg: Colors.white,
                onTap: () {
                  if (state == 'friends') {
                    openChat(context, widget.uid);
                  } else {
                    addFriend(context, widget.uid);
                  }
                },
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.mark_email_unread_outlined),
                      const SizedBox(width: 6),
                      Text(state == 'friends'
                          ? 'Message'
                          : state == 'sent'
                              ? 'Request sent'
                              : state == 'received'
                                  ? 'Accept'
                                  : 'Add Friend'),
                    ]),
              ),
            ),
            const SizedBox(width: 24),
            button(
              colors: const [
                Color(0xFFF8B878),
                Color(0xFFF9EF8C),
                Color(0xFFF0C050)
              ],
              fg: _brown,
              onTap: () => toggleFollow(context, widget.uid),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.add),
                const SizedBox(width: 6),
                FollowLabel(uid: widget.uid),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 12),
        child: Text(t,
            style: const TextStyle(
                color: _text, fontSize: 14, fontWeight: FontWeight.w700)),
      );

  Widget _grid(List<Widget> items) => LayoutBuilder(builder: (context, box) {
        final w = (box.maxWidth - 24) / 4;
        return Wrap(spacing: 8, runSpacing: 10, children: [
          for (final i in items) SizedBox(width: w, child: i),
        ]);
      });

  Widget _netImage(String url) {
    Widget none(BuildContext c, Object e, StackTrace? s) => const SizedBox();
    if (url.startsWith('data:')) {
      return Image.memory(base64Decode(url.substring(url.indexOf(',') + 1)),
          fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: none);
    }
    return Image.network(url, fit: BoxFit.contain, errorBuilder: none);
  }

  Widget _art(Widget child) => AspectRatio(aspectRatio: 1, child: child);

  Widget _profileTab(Map<String, dynamic> d) {
    final familyId = '${d['familyId'] ?? ''}';
    final counts = (d['giftCounts'] as Map?) ?? {};
    final gifts = [for (final g in (d['receivedGifts'] as List?) ?? []) '$g']
        .reversed
        .toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (familyId.isNotEmpty) _family(familyId),
      // صرف وہی بیج اور فریم جو یوزر کے پاس ہیں
      StreamBuilder<List<Map<String, dynamic>>>(
        stream: _bagStream,
        builder: (context, s) {
          Set<String> bag(String type) => {
                for (final m in s.data ?? const <Map<String, dynamic>>[])
                  if (m['type'] == type && '${m['image'] ?? ''}'.isNotEmpty)
                    '${m['image']}',
              };
          final badges = <String>{
            ...bag('badge'),
            for (final b in (d['badges'] as List?) ?? []) '$b',
          };
          final frames = bag('frame');
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (badges.isNotEmpty) ...[
                  _head('Badge'),
                  _grid([for (final u in badges) _art(_netImage(u))]),
                ],
                if (frames.isNotEmpty) ...[
                  _head('Frame'),
                  _grid([for (final u in frames) _art(_netImage(u))]),
                ],
              ]);
        },
      ),
      if (gifts.isNotEmpty) ...[
        _head('Gift'),
        _grid([for (final g in gifts) _gift(g, counts[g])]),
      ],
    ]);
  }

  Widget _gift(String key, dynamic count) {
    // پرانے گفٹ صرف emoji ہیں
    final icon = key.runes.length <= 4
        ? FittedBox(child: Text(key))
        : FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            future: _doc('gifts', key),
            builder: (context, s) {
              final m = s.data?.data() ?? {};
              final url = '${m['imageUrl'] ?? m['image'] ?? ''}';
              return url.isEmpty
                  ? const FittedBox(child: Text('🎁'))
                  : _netImage(url);
            },
          );
    return Column(children: [
      _art(Padding(padding: const EdgeInsets.all(4), child: icon)),
      if (count is num)
        Text('x${count.toInt()}',
            style: const TextStyle(color: Color(0xFF7A7466), fontSize: 12)),
    ]);
  }

  Widget _family(String familyId) =>
      FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: _doc('families', familyId),
        builder: (context, s) {
          final f = s.data?.data();
          if (f == null) return const SizedBox.shrink();
          final pic = '${f['avatar'] ?? ''}';
          return GestureDetector(
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const FamilyScreen())),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 6, bottom: 10),
                    child: Row(children: [
                      Expanded(
                        child: Text('Family',
                            style: TextStyle(
                                color: _text,
                                fontSize: 14,
                                fontWeight: FontWeight.w700)),
                      ),
                      Icon(Icons.chevron_right, color: Colors.black26),
                    ]),
                  ),
                  LayoutBuilder(builder: (context, box) {
                    final u = box.maxWidth / 650;
                    return SizedBox(
                      height: 142 * u,
                      child: Stack(children: [
                        Positioned.fill(
                            child: Image.asset('family_card.png',
                                fit: BoxFit.fill)),
                        Positioned(
                          left: 50 * u,
                          top: 26 * u,
                          width: 90 * u,
                          height: 90 * u,
                          child: ClipOval(
                            child: pic.isEmpty
                                ? const ColoredBox(
                                    color: _brown,
                                    child: Icon(Icons.groups,
                                        color: Colors.white))
                                : Image(
                                    image: NetworkOrData.image(pic),
                                    fit: BoxFit.cover),
                          ),
                        ),
                        Positioned(
                          left: 165 * u,
                          right: 150 * u,
                          top: 0,
                          bottom: 0,
                          child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${f['name'] ?? ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: const Color(0xFF4A3424),
                                        fontSize: 28 * u,
                                        fontWeight: FontWeight.w700)),
                                Text('${f['memberCount'] ?? 1} members',
                                    style: TextStyle(
                                        color: const Color(0xFF7A6250),
                                        fontSize: 20 * u)),
                              ]),
                        ),
                      ]),
                    );
                  }),
                ]),
          );
        },
      );

  // صرف وہی رشتہ دکھے جو لگایا گیا ہو
  Widget _relationTab(Map<String, dynamic> d, String photo, String name) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (field, title, color, icon) in const [
          ('cpUid', 'CP', Color(0xFF5A0A1E), Icons.favorite),
          ('brotherUid', 'Brother', Color(0xFF3D0C66), Icons.handshake),
          ('sisterUid', 'Sister', Color(0xFF0B2C8A), Icons.diamond),
        ])
          if (_s(d, field).isNotEmpty)
            FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              future: _doc('users', _s(d, field)),
              builder: (context, s) {
                final o = s.data?.data() ?? {};
                return Column(children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child:
                        Text(title, style: const TextStyle(color: Colors.grey)),
                  ),
                  Container(
                    height: 100,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _gold, width: 3),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _avatar(photo, name, 28),
                        Icon(icon, color: _gold, size: 40),
                        _avatar(_s(o, 'photoUrl'), _s(o, 'name'), 28),
                      ],
                    ),
                  ),
                ]);
              },
            ),
      ]);

  Widget _letter(String name) => Container(
        color: _purple,
        alignment: Alignment.center,
        child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
            style: const TextStyle(fontSize: 140, color: Colors.white)),
      );

  Widget _tabButton(int index, String label) {
    final selected = _tab == index;
    return InkWell(
      onTap: () => setState(() => _tab = index),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(label,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                color: selected ? Colors.black : Colors.black38)),
      ),
    );
  }
}

/// فیملی DP: لنک یا data:image
class NetworkOrData {
  static ImageProvider image(String v) => v.startsWith('data:')
      ? MemoryImage(base64Decode(v.substring(v.indexOf(',') + 1)))
      : NetworkImage(v) as ImageProvider;
}
