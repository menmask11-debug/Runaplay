import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'equipped_frame.dart';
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

// Dialog bottom sheet ke upar dikhta hai (SnackBar peeche chhup jata tha).
void _soon(BuildContext context, String what) {
  showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(content: Text('$what - coming soon')),
  );
}

void _soonText(BuildContext context, String text) {
  showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(content: Text(text)),
  );
}

Widget _actions(BuildContext context, String uid) {
  Widget button(String label, Color color) => Expanded(
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(46),
          ),
          onPressed: () => label == 'Chat'
              ? openChat(context, uid)
              : label == 'Follow'
                  ? toggleFollow(context, uid)
                  : _soon(context, label),
          child: label == 'Follow'
              ? FollowLabel(
                  uid: uid,
                  style: const TextStyle(fontWeight: FontWeight.w800))
              : Text(label,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      );

  return Row(children: [
    button('Follow', _purple),
    const SizedBox(width: 12),
    button('Gift', _pink),
    const SizedBox(width: 12),
    button('Chat', _purple),
  ]);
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
class UserFullProfilePage extends StatefulWidget {
  final String uid;
  const UserFullProfilePage({super.key, required this.uid});

  @override
  State<UserFullProfilePage> createState() => _UserFullProfilePageState();
}

class _UserFullProfilePageState extends State<UserFullProfilePage> {
  int _tab = 0; // 0 Profile, 1 Relationship

  @override
  void initState() {
    super.initState();
    recordVisit(widget.uid);
  }

  @override
  Widget build(BuildContext context) {
    final ref =
        FirebaseFirestore.instance.collection('users').doc(widget.uid);
    final isMe = FirebaseAuth.instance.currentUser?.uid == widget.uid;

    return Theme(
      data: ThemeData.light(useMaterial3: true),
      child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: ref.snapshots(),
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
            backgroundColor: Colors.white,
            body: SingleChildScrollView(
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
                  padding: const EdgeInsets.only(top: 2),
                  decoration: const BoxDecoration(
                    color: Color(0xFFA87B12), // sunehri kinara
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFFFBD6), Colors.white],
                        stops: [0, 0.7],
                      ),
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(31)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(36, 66, 36, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Flexible(
                                  child: RainbowText(name,
                                      enabled: special,
                                      style: const TextStyle(
                                          fontSize: 21,
                                          fontWeight: FontWeight.bold,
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
                                    Clipboard.setData(ClipboardData(text: id));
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
                                            fontSize: 10, color: Colors.white)),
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
                                    kind: LevelKind.gem, level: _n(d, 'level')),
                                LevelPill(
                                    kind: LevelKind.heart,
                                    level: _n(d, 'charmLevel')),
                                LevelPill(
                                    kind: LevelKind.game,
                                    level: _n(d, 'gameLevel')),
                              ]),
                              if (!isMe) ...[
                                const SizedBox(height: 16),
                                _actions(context, widget.uid),
                              ],
                            ],
                          ),
                        ),
                        Container(height: 16, color: const Color(0xFFF5F0D0)),
                        Row(children: [
                          Expanded(
                              child: Center(child: _tabButton(0, 'Profile'))),
                          Expanded(
                              child:
                                  Center(child: _tabButton(1, 'Relationship'))),
                        ]),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                          child: Column(children: [
                            if (_tab == 1) ...[
                              _relation('CP', const Color(0xFF5A0A1E),
                                  Icons.favorite, photo, name),
                              _relation('Brother', const Color(0xFF3D0C66),
                                  Icons.handshake, photo, name),
                              _relation('Sister', const Color(0xFF0B2C8A),
                                  Icons.diamond, photo, name),
                            ] else if (frame != null)
                              EquippedFrame(
                                  size: 90,
                                  frameUrl: frame,
                                  child: _avatar(photo, name, 45))
                            else if (tier != null)
                              TierBanner(tier: tier),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 37,
                  top: top - 51,
                  child: frame != null || tier != null
                      ? _framed(d, tier, 90, _avatar(photo, name, 45))
                      : CircleAvatar(
                          radius: 51,
                          backgroundColor: Colors.white,
                          child: _avatar(photo, name, 49)),
                ),
                Positioned(
                  left: 4,
                  right: 4,
                  top: 0,
                  child: SafeArea(
                    child: Row(children: [
                      const BackButton(color: Colors.white),
                      const Spacer(),
                      if (isMe)
                        IconButton(
                          icon: const Icon(Icons.edit_note,
                              color: Colors.white),
                          onPressed: () =>
                              Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => EditProfilePage(
                              name: name,
                              photoUrl: photo,
                              country: country,
                              countryLocked: d['countryChanged'] == true,
                            ),
                          )),
                        ),
                    ]),
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }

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
        padding: const EdgeInsets.fromLTRB(0, 8, 24, 8),
        child: Text(label,
            style: TextStyle(
                fontSize: 15,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                color: selected ? _purple : Colors.grey)),
      ),
    );
  }

  Widget _relation(String title, Color color, IconData icon, String photo,
          String name) =>
      Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(title, style: const TextStyle(color: Colors.grey)),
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
              Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, color: _gold, size: 40),
                if (title == 'CP')
                  const Text('0 Days', style: TextStyle(color: Colors.white)),
              ]),
              const CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white24,
                  child: Icon(Icons.person, color: Colors.white)),
            ],
          ),
        ),
      ]);
}
