import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import 'wallet_screen.dart';

// ---------------------------------------------------------------------------
// REGIONS (Edit Profile mein ye list dikhti hai)
// Firestore users/{uid} mein:
//   country (string)          -> user ka region
//   countryChanged (bool)     -> true ho to user dobara region nahi badal sakta
// Admin panel se region dobara khulwana ho to countryChanged = false kar do
// (ya country khud badal do).
// ---------------------------------------------------------------------------
const Map<String, String> _kRegionFlags = {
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

// ---------------------------------------------------------------------------
// VIP / SVIP TIERS (level 1 se 10 tak)
// Firestore users/{uid} mein ye fields:
//   vipLevel (number 1-10)   + vipUntil  (timestamp)
//   svipLevel (number 1-10)  + svipUntil (timestamp)
// Admin ko dena ho to Firebase console mein ye fields daal do.
// ---------------------------------------------------------------------------
const int kVipBasePrice = 100000; // VIP N ki qeemat = N x yeh (coins)
const int kSvipBasePrice = 500000; // SVIP N ki qeemat = N x yeh (coins)
const int kVipDays = 30;

// [dark, mid, accent] har level ke liye
const List<List<int>> _vipPal = [
  [0xFF1E3A5F, 0xFF3D6FA8, 0xFF8EC5FF], // 1
  [0xFF1B4D3E, 0xFF2E8B6E, 0xFF7CF0C0], // 2
  [0xFF3B2A6B, 0xFF6A4FD1, 0xFFC1A8FF], // 3
  [0xFF4A1F5E, 0xFF9341B8, 0xFFE59BFF], // 4
  [0xFF5A1A3C, 0xFFC02B7A, 0xFFFF9BCB], // 5
  [0xFF5C2A12, 0xFFD2691E, 0xFFFFC27A], // 6
  [0xFF4A3B00, 0xFFC9A227, 0xFFFFE27A], // 7
  [0xFF2E1065, 0xFF7B2FF7, 0xFFFFD86B], // 8
  [0xFF1A0B4A, 0xFF6A1B9A, 0xFFFFF0A8], // 9
  [0xFF12062E, 0xFF8E44FF, 0xFFFFE9A0], // 10
];

const List<List<int>> _svipPal = [
  [0xFF3D0A0A, 0xFFB71C1C, 0xFFFF8A80], // 1
  [0xFF4A1010, 0xFFD32F2F, 0xFFFFAB91], // 2
  [0xFF4E1A00, 0xFFE65100, 0xFFFFCC80], // 3
  [0xFF4E2F00, 0xFFEF8F00, 0xFFFFE082], // 4
  [0xFF4A3B00, 0xFFD4AF37, 0xFFFFF59D], // 5
  [0xFF3A0030, 0xFFAD1457, 0xFFFF80AB], // 6
  [0xFF2A0A4A, 0xFF7B1FA2, 0xFFEA80FC], // 7
  [0xFF0D1B4D, 0xFF2E5BFF, 0xFF9FC3FF], // 8
  [0xFF3A2A00, 0xFFFFB300, 0xFFFFF3B0], // 9
  [0xFF1A0505, 0xFFB8860B, 0xFFFFF176], // 10
];

class VipTier {
  final int level; // 1..10
  final bool svip;
  const VipTier(this.level, this.svip);

  List<int> get _p => (svip ? _svipPal : _vipPal)[level - 1];
  Color get dark => Color(_p[0]);
  Color get mid => Color(_p[1]);
  Color get accent => Color(_p[2]);
  String get label => svip ? 'SVIP$level' : 'VIP$level';
  int get price => (svip ? kSvipBasePrice : kVipBasePrice) * level;
}

int _clampLevel(int l) => l < 1 ? 1 : (l > 10 ? 10 : l);

/// Profile tasveer ke gird level wala frame (code se bana hua).
class VipFrame extends StatelessWidget {
  final double size;
  final VipTier tier;
  final Widget child;
  const VipFrame(
      {super.key, required this.size, required this.tier, required this.child});

  @override
  Widget build(BuildContext context) {
    final lv = tier.level;
    final ring = 3.0 + lv * 0.7;
    final outer = size + ring * 2 + 4;
    final a = tier.accent;
    return SizedBox(
      width: outer + 16,
      height: outer + 16,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: outer,
            height: outer,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(colors: [a, tier.mid, a, tier.dark, a]),
              boxShadow: [
                BoxShadow(
                  color: a.withOpacity(0.55),
                  blurRadius: 4.0 + lv * 1.5,
                  spreadRadius: lv * 0.3,
                ),
              ],
            ),
          ),
          Container(
            width: size + 4,
            height: size + 4,
            decoration: BoxDecoration(shape: BoxShape.circle, color: tier.dark),
          ),
          SizedBox(width: size, height: size, child: ClipOval(child: child)),
          if (lv >= 4)
            Positioned(
              top: 0,
              child: Icon(
                tier.svip ? Icons.workspace_premium : Icons.stars_rounded,
                size: 16 + lv * 0.8,
                color: a,
              ),
            ),
          if (lv >= 7)
            Positioned(
                left: 0,
                child: Icon(Icons.diamond_rounded, size: 14, color: a)),
          if (lv >= 7)
            Positioned(
                right: 0,
                child: Icon(Icons.diamond_rounded, size: 14, color: a)),
          if (lv >= 10)
            Positioned(
                bottom: 0,
                child: Icon(Icons.auto_awesome, size: 16, color: a)),
        ],
      ),
    );
  }
}

/// "VIP8" jaisa banner.
class TierBanner extends StatelessWidget {
  final VipTier tier;
  const TierBanner({super.key, required this.tier});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient:
            LinearGradient(colors: [tier.accent, tier.mid, tier.accent]),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: tier.dark,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.workspace_premium, size: 20, color: tier.accent),
            const SizedBox(width: 6),
            Text(
              tier.label,
              style: TextStyle(
                color: tier.accent,
                fontWeight: FontWeight.w900,
                fontSize: 20,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.workspace_premium, size: 20, color: tier.accent),
          ],
        ),
      ),
    );
  }
}

/// Use this in home.dart instead of ProfileTab. It reads the user's data
/// from Firestore (users/{uid}) and shows the new profile layout.
class MeTab extends StatefulWidget {
  const MeTab({super.key});

  @override
  State<MeTab> createState() => _MeTabState();
}

class _MeTabState extends State<MeTab> {
  @override
  void initState() {
    super.initState();
    _ensureDisplayId();
  }

  /// Har user ko sirf ek dafa series wala ID milta hai (100001, 100002, ...).
  /// Counter Firestore mein counters/users -> last mein rehta hai.
  Future<void> _ensureDisplayId() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final db = FirebaseFirestore.instance;
    final userRef = db.collection('users').doc(user.uid);
    final counterRef = db.collection('counters').doc('users');
    try {
      await db.runTransaction((tx) async {
        final userSnap = await tx.get(userRef);
        final existing = userSnap.data()?['displayId'];
        // pehle se ID hai to kuch nahi karna
        if (existing is num) return;
        if (existing is String && existing.trim().isNotEmpty) return;

        final cSnap = await tx.get(counterRef);
        final last = ((cSnap.data()?['last'] ?? 100000) as num).toInt();
        final next = last + 1;
        tx.set(counterRef, {'last': next}, SetOptions(merge: true));
        tx.set(userRef, {'displayId': next}, SetOptions(merge: true));
      });
    } catch (_) {
      // fail ho to agli dafa dobara koshish hogi
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref.snapshots(),
      builder: (context, snap) {
        final d = snap.data?.data() ?? {};
        int n(String k) => ((d[k] ?? 0) as num).toInt();
        DateTime? t(String k) {
          final v = d[k];
          return v is Timestamp ? v.toDate() : null;
        }

        // Edit Profile se badla hua naam / tasveer pehle, warna Google wala
        final savedName = ((d['name'] ?? '') as String).trim();
        final savedPhoto = ((d['photoUrl'] ?? '') as String).trim();

        return ProfileScreen(
          name: savedName.isNotEmpty ? savedName : (user.displayName ?? 'User'),
          userId: '${d['displayId'] ?? '...'}',
          photoUrl: savedPhoto.isNotEmpty ? savedPhoto : user.photoURL,
          country: ((d['country'] ?? '') as String).trim(),
          countryLocked: d['countryChanged'] == true,
          following: n('following'),
          visitors: n('visitors'),
          followers: n('followers'),
          vipUntil: t('vipUntil'),
          svipUntil: t('svipUntil'),
          vipLevel: n('vipLevel'),
          svipLevel: n('svipLevel'),
          isCoinSeller: d['isCoinSeller'] == true,
          sellerCoins: n('sellerCoins'),
        );
      },
    );
  }
}

class ProfileScreen extends StatelessWidget {
  final String name;
  final String userId;
  final String? photoUrl;
  final String country;
  final bool countryLocked;
  final int following;
  final int visitors;
  final int followers;
  final DateTime? vipUntil;
  final DateTime? svipUntil;
  final int vipLevel;
  final int svipLevel;
  final bool isCoinSeller;
  final int sellerCoins;

  const ProfileScreen({
    super.key,
    required this.name,
    required this.userId,
    this.photoUrl,
    this.country = '',
    this.countryLocked = false,
    this.following = 0,
    this.visitors = 0,
    this.followers = 0,
    this.vipUntil,
    this.svipUntil,
    this.vipLevel = 0,
    this.svipLevel = 0,
    this.isCoinSeller = false,
    this.sellerCoins = 0,
  });

  void _open(BuildContext context, String title, {Widget? page}) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => page ?? PlaceholderPage(title: title),
    ));
  }

  bool _on(DateTime? t) => t != null && t.isAfter(DateTime.now());

  /// Sab se ooncha chalta hua tier (SVIP pehle).
  VipTier? get _tier {
    if (_on(svipUntil)) return VipTier(_clampLevel(svipLevel), true);
    if (_on(vipUntil)) return VipTier(_clampLevel(vipLevel), false);
    return null;
  }

  static const _tools = <(IconData, String)>[
    (Icons.military_tech, 'Level'),
    (Icons.family_restroom, 'Family'),
    (Icons.favorite, 'CP'),
    (Icons.people, 'Brother and Sister'),
    (Icons.mail, 'Invite Friends'),
    (Icons.mic, 'Host & Agency'),
    (Icons.bar_chart, 'BD Manage'),
    (Icons.headset_mic, 'Contact us'),
    (Icons.badge, 'Become a Manager'),
    (Icons.settings, 'Setting'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF4F1FA),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.black87),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _header(context),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Expanded(
                  child: _vipCard(
                    'VIP',
                    'VIP Center',
                    const [Color(0xFF3A1C8F), Color(0xFF7B4DFF)],
                    () => _open(context, 'VIP Center',
                        page: const VipScreen(svip: false)),
                    active: _on(vipUntil),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _vipCard(
                    'SVIP',
                    'SVIP Center',
                    const [Color(0xFF8B1A1A), Color(0xFFE53935)],
                    () => _open(context, 'SVIP Center',
                        page: const VipScreen(svip: true)),
                    active: _on(svipUntil),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            _card(Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _tile(Icons.account_balance_wallet, 'Wallet',
                    () => _open(context, 'Wallet', page: const WalletScreen())),
                _tile(Icons.storefront, 'Store',
                    () => _open(context, 'Store')),
                _tile(Icons.backpack, 'Bag', () => _open(context, 'Bag')),
                _tile(Icons.card_giftcard, 'Reward',
                    () => _open(context, 'Reward')),
              ],
            )),
            const SizedBox(height: 16),
            _card(Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('My Tool',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.9,
                  children: [
                    for (final t in [
                      ..._tools,
                      if (isCoinSeller)
                        (Icons.currency_exchange, 'Recharge Agency'),
                    ])
                      _gridItem(
                        t.$1,
                        t.$2,
                        () => _open(context, t.$2,
                            page: t.$2 == 'Setting'
                                ? const SettingPage()
                                : t.$2 == 'Recharge Agency'
                                    ? const RechargeAgencyPage()
                                    : null),
                      ),
                  ],
                ),
              ],
            )),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final tier = _tier;
    final hasPhoto = (photoUrl ?? '').isNotEmpty;
    final avatar = SizedBox(
      width: 76,
      height: 76,
      child: CircleAvatar(
        radius: 38,
        backgroundColor: Colors.deepPurple,
        backgroundImage: hasPhoto ? NetworkImage(photoUrl!) : null,
        child: hasPhoto
            ? null
            : Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 34, color: Colors.white)),
      ),
    );
    final nameColor = tier == null ? Colors.pinkAccent : Colors.white;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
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
            const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(children: [
        if (tier != null) ...[
          TierBanner(tier: tier),
          const SizedBox(height: 12),
        ],
        Row(children: [
          tier == null
              ? avatar
              : VipFrame(size: 72, tier: tier, child: avatar),
          const SizedBox(width: 10),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: nameColor)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: Colors.blue,
                      borderRadius: BorderRadius.circular(12)),
                  child: Text('ID $userId',
                      style: const TextStyle(color: Colors.white)),
                ),
                if (country.isNotEmpty)
                  _badge(
                    '${_kRegionFlags[country] ?? '🌍'} $country',
                    tier == null
                        ? const Color(0xFFEDE7F6)
                        : const Color(0x33FFFFFF),
                    tier == null ? Colors.deepPurple : Colors.white,
                  ),
                if (tier != null) _badge(tier.label, tier.mid, tier.accent),
              ]),
            ]),
          ),
          IconButton(
            icon: Icon(Icons.edit_square,
                color: tier == null ? Colors.black54 : Colors.white70),
            onPressed: () => _open(
              context,
              'Edit Profile',
              page: EditProfilePage(
                name: name,
                photoUrl: photoUrl,
                country: country,
                countryLocked: countryLocked,
              ),
            ),
          ),
        ]),
        const SizedBox(height: 20),
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _stat(following, 'Following', tier),
          _stat(visitors, 'Visitors', tier),
          _stat(followers, 'Followers', tier),
        ]),
      ]),
    );
  }

  Widget _badge(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
            color: bg, borderRadius: BorderRadius.circular(12)),
        child: Text(text,
            style: TextStyle(color: fg, fontWeight: FontWeight.bold)),
      );

  Widget _stat(int n, String label, VipTier? tier) => Column(children: [
        Text('$n',
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: tier == null ? Colors.deepPurple : tier.accent)),
        Text(label,
            style: TextStyle(
                color: tier == null ? Colors.grey : Colors.white70)),
      ]);

  Widget _vipCard(
      String title, String btn, List<Color> colors, VoidCallback onTap,
      {bool active = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 110,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.amber)),
            Text(active ? 'Active  ›' : '$btn  ›',
                style: const TextStyle(color: Colors.white)),
          ],
        
