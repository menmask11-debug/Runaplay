import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'equipped_frame.dart';
import 'level_pill.dart';
import 'profile_screen.dart';
import 'rainbow_text.dart';

// Pehla tap   -> showUserCard(context, uid)  (chota card)
// Card par tap -> UserFullProfilePage        (poora profile)
// uid = users/{uid} document ka id.

void showUserCard(BuildContext context, String uid) {
  if (uid.isEmpty) return;
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => UserCardSheet(uid: uid),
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
    if (isSpecialId(d['displayId']))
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
          const Color(0xFF8A5A0C)),
    if (tier != null) _chip(tier.label, tier.mid, tier.accent),
    // تین لیول کی نئی گولیاں (تصویر والی): ہیرا، دل، گیم پیڈ
    LevelPill(kind: LevelKind.gem, level: _n(d, 'level')),
    LevelPill(kind: LevelKind.heart, level: _n(d, 'charmLevel')),
    LevelPill(kind: LevelKind.game, level: _n(d, 'gameLevel')),
    if (d['isAgency'] == true)
      _chip('Agency', const Color(0xFF5A0A1E), Colors.white),
    if (d['isBd'] == true || d['isBD'] == true)
      _chip('BD', Colors.green, Colors.white),
    if (d['isBdLeader'] == true)
      _chip('BD Leader', const Color(0xFF00695C), Colors.white),
    if (d['isHost'] == true) _chip('Host', _pink, Colors.white),
    // admin panel se diye gaye roles
    if (d['isSuperAdmin'] == true)
      _chip('Super Admin', const Color(0xFFB71C1C), Colors.white),
    if (d['isStaffAdmin'] == true)
      _chip('Admin', const Color(0xFFE65100), Colors.white),
    if (d['isCs'] == true) _chip('CS', const Color(0xFF1565C0), Colors.white),
    if (d['isAssistant'] == true)
      _chip('Assistant', const Color(0xFF455A64), Colors.white),
    if (d['isCoinSeller'] == true)
      _chip('Coin Seller', _purple, Colors.white),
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

Widget _actions(BuildContext context) {
  Widget button(String label, Color color) => Expanded(
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(46),
          ),
          onPressed: () => _soon(context, label),
          child: Text(label,
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      );

  return Row(children: [
    button('Follow', _purple),
    const SizedBox(width: 12),
    button('Gift', _pink),
  ]);
}

// ---------------------------------------------------------------------------
// 1) CHOTA PROFILE CARD
// ---------------------------------------------------------------------------
class UserCardSheet extends StatelessWidget {
  final String uid;
  const UserCardSheet({super.key, required this.uid});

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
        final tier = _tierOf(d);
        final sub = tier == null ? Colors.black54 : Colors.white70;
        final numColor = tier == null ? Colors.black87 : tier.accent;
        final avatar = _avatar(_s(d, 'photoUrl'), name, 38);

        return GestureDetector(
          onTap: () {
            final nav = Navigator.of(context);
            nav.pop();
            nav.push(MaterialPageRoute(
                builder: (_) => UserFullProfilePage(uid: uid)));
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            decoration: BoxDecoration(
              color: tier == null ? Colors.white : null,
              gradient: tier == null
                  ? null
                  : LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [tier.dark, tier.mid],
                    ),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              top: false,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (tier != null) ...[
                  TierBanner(tier: tier),
                  const SizedBox(height: 12),
                ],
                _framed(d, tier, 76, avatar),
                const SizedBox(height: 8),
                RainbowText(
                  name,
                  enabled: isSpecialId(d['displayId']),
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: tier == null ? _pink : Colors.white),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 4, children: _chips(d)),
                const SizedBox(height: 14),
                _stats(d, numColor, sub),
                if (!isMe) ...[
                  const SizedBox(height: 14),
                  _actions(context),
                ],
                const SizedBox(height: 10),
                Text('Tap card for full profile',
                    style: TextStyle(color: sub, fontSize: 12)),
              ]),
            ),
          ),
        );
      },
    );
  }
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
  int _tab = 0; // 0 Relationship, 1 Frame, 2 Gift

  @override
  Widget build(BuildContext context) {
    final ref =
        FirebaseFirestore.instance.collection('users').doc(widget.uid);
    final isMe = FirebaseAuth.instance.currentUser?.uid == widget.uid;
    final coverHeight = MediaQuery.of(context).size.height * 0.40;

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
          final small = _avatar(photo, name, 30);
          final frame = frameUrlFrom(d);

          return Scaffold(
            backgroundColor: Colors.white,
            body: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverAppBar(
                  expandedHeight: coverHeight,
                  backgroundColor: _purple,
                  foregroundColor: Colors.white,
                  actions: [
                    if (isMe)
                      IconButton(
                        icon: const Icon(Icons.edit_note),
                        onPressed: () =>
                            Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => EditProfilePage(
                            name: name,
                            photoUrl: photo,
                            country: _s(d, 'country'),
                            countryLocked: d['countryChanged'] == true,
                          ),
                        )),
                      ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: photo.isNotEmpty
                        ? Image.network(photo,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _letter(name))
                        : _letter(name),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: RainbowText(
                              name,
                              enabled: isSpecialId(d['displayId']),
                              style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: _pink),
                            ),
                          ),
                          _framed(d, tier, 60, small),
                        ]),
                        const SizedBox(height: 10),
                        Wrap(spacing: 6, runSpacing: 6, children: _chips(d)),
                        const SizedBox(height: 16),
                        _stats(d, Colors.black87, Colors.grey),
                        if (!isMe) ...[
                          const SizedBox(height: 16),
                          _actions(context),
                        ],
                        const SizedBox(height: 14),
                        Row(children: [
                          _tabButton(0, 'Relationship'),
                          _tabButton(1, 'Frame'),
                          _tabButton(2, 'Gift'),
                        ]),
                        const SizedBox(height: 8),
                        if (_tab == 0) ...[
                          _relation('CP', const Color(0xFF5A0A1E),
                              Icons.favorite, photo, name),
                          _relation('Brother', const Color(0xFF3D0C66),
                              Icons.handshake, photo, name),
                          _relation('Sister', const Color(0xFF0B2C8A),
                              Icons.diamond, photo, name),
                        ] else if (_tab == 1 && frame != null)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: EquippedFrame(
                                  size: 90,
                                  frameUrl: frame,
                                  child: _avatar(photo, name, 45)),
                            ),
                          )
                        else if (_tab == 1 && tier != null)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: TierBanner(tier: tier),
                            ),
                          )
                        else
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(40),
                              child: Text(
                                  _tab == 1 ? 'No frames yet' : 'No gifts yet',
                                  style: const TextStyle(color: Colors.grey)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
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
