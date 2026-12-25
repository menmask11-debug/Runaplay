import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import 'account_login.dart';
import 'bag_screen.dart';
import 'cp_space_screen.dart';
import 'equipped_frame.dart';
import 'family_screen.dart';
import 'inline_edit.dart';
import 'store_screen.dart';
import 'user_profile_view.dart';
import 'vip_center.dart';
import 'rainbow_text.dart';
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
// VIP ki nayi qeematein (30 din), level 1 se 10 tak
const List<int> kVipPrices = [
  30000000, 60000000, 90000000, 120000000, 180000000,
  240000000, 300000000, 390000000, 480000000, 600000000,
];
// purana (ab VIP ke liye istemal nahi hota; doosri files na toot'ein isliye rakha hai)
const int kVipBasePrice = 100000;
const int kSvipBasePrice = 500000; // SVIP N ki qeemat = N x yeh (coins)
const int kVipDays = 30;

// [dark, mid, accent] har level ke liye
const List<List<int>> _vipPal = [
  [0xFF0F2347, 0xFF2F5DA8, 0xFFDCE9FF], // 1  neela / safed bheriya
  [0xFF0B2A4A, 0xFF2A7FC9, 0xFF7FD3FF], // 2  neela / barfeela
  [0xFF3A2218, 0xFF2F903F, 0xFFE8A06A], // 3  copper / bronze
  [0xFF0B3B2E, 0xFF1E8F66, 0xFF6BF2B5], // 4  sabz
  [0xFF074411, 0xFF1CC137, 0xFFFFB066], // 5  narangi / tiger
  [0xFF4A0F1A, 0xFFC02B3A, 0xFFFF7A85], // 6  surkh
  [0xFF0F4418, 0xFF24B93D, 0xFFFFE08A], // 7  sunehri / haathi
  [0xFF2E1065, 0xFF7B2FF7, 0xFFCDB0FF], // 8  jaamni
  [0xFF4A0B2E, 0xFFD81B8A, 0xFFFF9BD0], // 9  gulabi
  [0xFF0B1230, 0xFF2A4C9C, 0xFFFFE08A], // 10 gehra neela / sunehri
];

const List<List<int>> _svipPal = [
  [0xFF3D0A0A, 0xFFB71C1C, 0xFFFF8A80], // 1
  [0xFF4A1010, 0xFFD32F2F, 0xFFFFAB91], // 2
  [0xFF4E1A00, 0xFF00D423, 0xFFFFCC80], // 3
  [0xFF00480C, 0xFF00DC25, 0xFFFFE082], // 4
  [0xFF00440B, 0xFF2BCA46, 0xFFFFF59D], // 5
  [0xFF3A0030, 0xFFAD1457, 0xFFFF80AB], // 6
  [0xFF2A0A4A, 0xFF7B1FA2, 0xFFEA80FC], // 7
  [0xFF0D1B4D, 0xFF2E5BFF, 0xFF9FC3FF], // 8
  [0xFF003509, 0xFF00EB27, 0xFFFFF3B0], // 9
  [0xFF1A0505, 0xFF0AA925, 0xFFFFF176], // 10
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
  int get price => svip ? kSvipBasePrice * level : kVipPrices[level - 1];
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
          gender: (d['gender'] ?? '') as String,
          frameUrl: frameUrlFrom(d), // بیگ سے لگایا ہوا فریم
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
  final String? frameUrl;
  final String gender;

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
    this.frameUrl,
    this.gender = '',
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

  // (PNG file ka naam, label)
  static const _tools = <(String, String)>[
    ('tool_level.png', 'Level'),
    ('tool_family.png', 'Family'),
    ('tool_cp.png', 'CP'),
    ('tool_brother.png', 'Brother and Sister'),
    ('tool_invite.png', 'Invite Friends'),
    ('tool_host.png', 'Host & Agency'),
    ('tool_bd.png', 'BD Manage'),
    ('tool_contact.png', 'Contact us'),
    ('tool_manager.png', 'Become a Manager'),
    ('tool_setting.png', 'Setting'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFFAF7F1),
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
                    'me_vip.png',
                    () => _open(context, 'VIP Center',
                        page: const VipCenterScreen(svip: false)),
                    active: _on(vipUntil),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _vipCard(
                    'me_svip.png',
                    () => _open(context, 'SVIP Center',
                        page: const VipCenterScreen(svip: true)),
                    active: _on(svipUntil),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            _card(Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _tile('me_wallet.png', 'Wallet',
                    () => _open(context, 'Wallet', page: const WalletScreen())),
                _tile('me_store.png', 'Store',
                    () => _open(context, 'Store', page: StoreScreen())),
                _tile('me_bag.png', 'Bag',
                    () => _open(context, 'Bag', page: BagScreen())),
                _tile('me_reward.png', 'Reward',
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
                // FIX: childAspectRatio ki jagah muqarrar unchai (mainAxisExtent)
                // taake kisi bhi phone par lable overflow na ho.
                GridView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    mainAxisExtent: 112,
                  ),
                  children: [
                    for (final t in [
                      ..._tools,
                      if (isCoinSeller) ('me_wallet.png', 'Recharge Agency'),
                    ])
                      _gridItem(
                        t.$1,
                        t.$2,
                        () => _open(context, t.$2,
                            page: t.$2 == 'Setting'
                                ? const SettingPage()
                                : t.$2 == 'Recharge Agency'
                                    ? const RechargeAgencyPage()
                                    : t.$2 == 'CP'
                                        ? const CpSpaceScreen()
                                        : t.$2 == 'Family'
                                            ? const FamilyScreen()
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
    final special = isSpecialId(userId); // short ID (1 - 99999) => rang badalta
    final hasPhoto = (photoUrl ?? '').isNotEmpty;
    final hasFrame = (frameUrl ?? '').isNotEmpty;
    final avatar = SizedBox(
      width: 76,
      height: 76,
      child: CircleAvatar(
        radius: 38,
        backgroundColor: const Color(0xFF0B7F1E),
        backgroundImage: hasPhoto ? NetworkImage(photoUrl!) : null,
        child: hasPhoto
            ? null
            : Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 34, color: Colors.white)),
      ),
    );
    // بیگ والا فریم پہلے، ورنہ VIP فریم، ورنہ سادہ اوتار
    final Widget framedAvatar = hasFrame
        ? EquippedFrame(size: 76, frameUrl: frameUrl, child: avatar)
        : (tier == null
            ? avatar
            : VipFrame(size: 72, tier: tier, child: avatar));

    void openProfile() => _open(context, 'Profile',
        page: UserFullProfilePage(
            uid: FirebaseAuth.instance.currentUser!.uid));
    const purple = Color(0xFF6A1FB5);

    return Stack(children: [
      // cover: RunaPlay ki apni tasveer
      SizedBox(
        height: 230,
        width: double.infinity,
        child: Image.asset('profile_cover.png',
            fit: BoxFit.cover, alignment: const Alignment(0.85, 0)),
      ),
      Container(
        margin: const EdgeInsets.only(top: 205),
        padding: const EdgeInsets.only(bottom: 14),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(children: [
          SizedBox(
            height: 96,
            child: Row(children: [
              const SizedBox(width: 128),
              Expanded(
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(
                          child: RainbowText(name,
                          enabled: special,
                          style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFC0566B))),
                        ),
                        if (gender.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          GenderBadge(gender: gender),
                        ],
                      ]),
                      const SizedBox(height: 4),
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 2),
                          decoration: BoxDecoration(
                              color: Colors.blue,
                              borderRadius: BorderRadius.circular(12)),
                          child: const Text('ID',
                              style: TextStyle(color: Colors.white)),
                        ),
                        const SizedBox(width: 6),
                        RainbowText(userId,
                            enabled: special,
                            style: const TextStyle(
                                fontSize: 18, color: Color(0xFFC0566B))),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: userId));
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('ID copied')));
                          },
                          child: const Icon(Icons.copy,
                              size: 18, color: Colors.grey),
                        ),
                      ]),
                    ]),
              ),
              IconButton(
                icon: const Icon(Icons.edit_square, color: Colors.grey),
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
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _stat(following, 'Following', purple)),
            Container(width: 1, height: 36, color: Colors.black12),
            Expanded(child: _stat(visitors, 'Visitors', purple)),
            Container(width: 1, height: 36, color: Colors.black12),
            Expanded(child: _stat(followers, 'Followers', purple)),
          ]),
        ]),
      ),
      Positioned(
        left: 10,
        top: 180,
        child: GestureDetector(
          onTap: openProfile,
          child: SizedBox(
              width: 112, height: 112, child: Center(child: framedAvatar)),
        ),
      ),
    ]);
  }

  Widget _stat(int n, String label, Color color) => Column(children: [
        Text('$n',
            style: TextStyle(
                fontSize: 26, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: const TextStyle(color: Colors.grey)),
      ]);

  /// VIP / SVIP card: poora card PNG tasveer hai (me_vip.png / me_svip.png).
  /// FIX: muqarrar unchai (110) ki jagah AspectRatio 1.9 : 1, taake tasveer
  /// kisi bhi phone par kate bina poori dikhe ("V" / "S" na kate).
  Widget _vipCard(String asset, VoidCallback onTap, {bool active = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AspectRatio(
          aspectRatio: 2.39, // banner ki apni shakal, taake poora nazar aaye
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(asset,
                  fit: BoxFit.contain, filterQuality: FilterQuality.high),
              if (active)
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(10)),
                    child: const Text('Active',
                        style: TextStyle(color: Colors.white, fontSize: 12)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(Widget child) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: child,
      );

  Widget _tile(String asset, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Column(children: [
          Image.asset(asset, width: 48, height: 48),
          const SizedBox(height: 6),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );

  /// FIX: Flexible + ellipsis + muqarrar text scale => overflow nahi hoga.
  Widget _gridItem(String asset, String label, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
              color: const Color(0xFFF1F1F4),
              borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Image.asset(asset, width: 36, height: 36),
            const SizedBox(height: 4),
            Flexible(
              child: Text(label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textScaler: const TextScaler.linear(1.0),
                  style: const TextStyle(
                      fontSize: 12, height: 1.15, color: Colors.black54)),
            ),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
// EDIT PROFILE (naam, DP, region - region sirf ek baar)
// ---------------------------------------------------------------------------
class EditProfilePage extends StatefulWidget {
  final String name;
  final String? photoUrl;
  final String country;
  final bool countryLocked;

  const EditProfilePage({
    super.key,
    required this.name,
    this.photoUrl,
    this.country = '',
    this.countryLocked = false,
  });

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  static const _ink = Color(0xFF3B1E45);
  bool _busy = false;

  DocumentReference<Map<String, dynamic>> get _ref => FirebaseFirestore.instance
      .collection('users')
      .doc(FirebaseAuth.instance.currentUser!.uid);

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<bool> _write(Map<String, dynamic> data) async {
    try {
      await _ref.set(data, SetOptions(merge: true));
      return true;
    } catch (_) {
      _toast('Save failed. Try again.');
      return false;
    }
  }

  /// Gallery se tasveer le kar Cloudinary par upload karta hai.
  Future<String?> _pickAndUpload() async {
    try {
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 800,
          maxHeight: 800,
          imageQuality: 80);
      if (x == null) return null;
      if (mounted) setState(() => _busy = true);
      final request = http.MultipartRequest('POST',
          Uri.parse('https://api.cloudinary.com/v1_1/umohbbwi/image/upload'))
        ..fields['upload_preset'] = 'runaplay_profiles'
        ..files.add(await http.MultipartFile.fromPath('file', x.path));
      final response = await request.send();
      final body = await response.stream.bytesToString();
      if (response.statusCode == 200) {
        return jsonDecode(body)['secure_url'] as String;
      }
      _toast('Photo upload failed');
    } catch (_) {
      _toast('Photo upload failed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    return null;
  }

  Future<void> _changePhoto() async {
    final url = await _pickAndUpload();
    if (url == null || !await _write({'photoUrl': url})) return;
    try {
      await FirebaseAuth.instance.currentUser?.updatePhotoURL(url);
    } catch (_) {}
  }

  Future<String?> _choose(Map<String, String> options) {
    return showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          for (final e in options.entries)
            ListTile(
                title: Text(e.value), onTap: () => Navigator.pop(c, e.key)),
        ]),
      ),
    );
  }

  Future<void> _editName(String v) async {
    if (v.isEmpty) return _toast('Name cannot be empty');
    if (!await _write({'name': v})) return;
    try {
      await FirebaseAuth.instance.currentUser?.updateDisplayName(v);
    } catch (_) {}
  }

  Future<void> _editGender() async {
    final v = await _choose(const {'Male': 'Male', 'Female': 'Female'});
    if (v != null) await _write({'gender': v});
  }

  Future<void> _editBirthday() async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime(2000),
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
    );
    if (d == null) return;
    String two(int n) => n.toString().padLeft(2, '0');
    await _write({'birthday': '${two(d.day)}/${two(d.month)}/${d.year}'});
  }

  Future<void> _editCountry() async {
    final v = await _choose({
      for (final e in _kRegionFlags.entries) e.key: '${e.value}  ${e.key}'
    });
    if (v == null) return;
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final data = (await tx.get(_ref)).data() ?? {};
        final stored = ((data['country'] ?? '') as String).trim();
        if (v == stored) return;
        if (data['countryChanged'] == true) throw Exception('region_locked');
        tx.set(
            _ref,
            {'country': v, if (stored.isNotEmpty) 'countryChanged': true},
            SetOptions(merge: true));
      });
    } catch (_) {
      _toast('Region could not be changed');
    }
  }

  Future<void> _albumTap(List<String> album, int i) async {
    if (i < album.length) {
      final v = await _choose(const {'remove': 'Remove photo'});
      if (v != null) await _write({'album': [...album]..removeAt(i)});
      return;
    }
    final url = await _pickAndUpload();
    if (url != null) await _write({'album': [...album, url]});
  }

  Widget _card(Widget child) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: child,
      );

  Widget _row(String label, String value, VoidCallback? onTap) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(children: [
            Text(label, style: const TextStyle(fontSize: 15, color: _ink)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(value,
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, color: Colors.grey)),
            ),
            Icon(Icons.chevron_right,
                color: onTap == null ? Colors.transparent : Colors.grey),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(
          brightness: Brightness.light,
          colorSchemeSeed: const Color(0xFF7B1FA2)),
      child: Scaffold(
        backgroundColor: const Color(0xFFFDF5FE),
        body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _ref.snapshots(),
          builder: (context, snap) {
            final d = snap.data?.data() ?? {};
            final name = (d['name'] ?? widget.name) as String;
            final photo = (d['photoUrl'] ?? widget.photoUrl ?? '') as String;
            final gender = (d['gender'] ?? '') as String;
            final birthday = (d['birthday'] ?? '') as String;
            final country = (d['country'] ?? widget.country) as String;
            final bio = (d['bio'] ?? '') as String;
            final locked = d['countryChanged'] == true;
            final album = List<String>.from(d['album'] ?? const []);

            return Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.15, 0.35],
                  colors: [
                    Color(0xFF8B4DFF),
                    Color(0xFFF0CCFF),
                    Color(0xFFFDF5FE),
                  ],
                ),
              ),
              child: SafeArea(
                child: ListView(children: [
                  Row(children: [
                    IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new),
                        onPressed: () => Navigator.pop(context)),
                    const Expanded(
                      child: Text('Edit Information',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 20, color: _ink)),
                    ),
                    const SizedBox(width: 48),
                  ]),
                  if (_busy) const LinearProgressIndicator(),
                  const SizedBox(height: 16),
                  Center(
                    child: GestureDetector(
                      onTap: _busy ? null : _changePhoto,
                      child: Container(
                        width: 78,
                        height: 78,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF7B1FA2),
                          borderRadius: BorderRadius.circular(18),
                          image: photo.isEmpty
                              ? null
                              : DecorationImage(
                                  image: NetworkImage(photo),
                                  fit: BoxFit.cover),
                        ),
                        child: photo.isNotEmpty
                            ? null
                            : Text(
                                name.isEmpty ? '?' : name[0].toUpperCase(),
                                style: const TextStyle(
                                    fontSize: 40, color: Colors.white)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(name,
                        style: const TextStyle(fontSize: 16, color: _ink)),
                    if (gender.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      GenderBadge(gender: gender),
                    ],
                  ]),
                  const SizedBox(height: 16),
                  _card(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InlineEdit(
                          value: name,
                          maxLength: 20,
                          align: TextAlign.right,
                          onSave: _editName,
                          builder: (field, start) => field == null
                              ? _row('User Name', name, start)
                              : Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  child: Row(children: [
                                    const Text('User Name',
                                        style: TextStyle(
                                            fontSize: 15, color: _ink)),
                                    const SizedBox(width: 12),
                                    Expanded(child: field),
                                  ]),
                                ),
                        ),
                        _row('Gender', gender, _editGender),
                        _row('Birthday', birthday, _editBirthday),
                        _row('Country', country, locked ? null : _editCountry),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text('About Me',
                              style: TextStyle(fontSize: 15, color: _ink)),
                        ),
                        InlineEdit(
                          value: bio,
                          maxLength: 150,
                          maxLines: 4,
                          onSave: (v) async {
                            await _write({'bio': v});
                          },
                          builder: (field, start) => GestureDetector(
                            onTap: start,
                            child: Container(
                              width: double.infinity,
                              height: 130,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                  color: const Color(0xFFF5F5F5),
                                  borderRadius: BorderRadius.circular(14)),
                              child: Column(children: [
                                Expanded(
                                  child: Align(
                                      alignment: Alignment.topLeft,
                                      child: field ?? Text(bio)),
                                ),
                                Align(
                                  alignment: Alignment.bottomRight,
                                  child: Text('${bio.length}/150',
                                      style:
                                          const TextStyle(color: Colors.grey)),
                                ),
                              ]),
                            ),
                          ),
                        ),
                      ])),
                  _card(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.all(4),
                          child: Text('Photo Album',
                              style: TextStyle(fontSize: 15, color: _ink)),
                        ),
                        const SizedBox(height: 8),
                        Row(children: [
                          for (var i = 0; i < 4; i++)
                            Expanded(
                              child: GestureDetector(
                                onTap:
                                    _busy ? null : () => _albumTap(album, i),
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: Container(
                                    margin: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF5F5F5),
                                      borderRadius: BorderRadius.circular(14),
                                      image: i < album.length
                                          ? DecorationImage(
                                              image: NetworkImage(album[i]),
                                              fit: BoxFit.cover)
                                          : null,
                                    ),
                                    child: i < album.length
                                        ? null
                                        : const Icon(Icons.add,
                                            size: 32, color: Colors.grey),
                                  ),
                                ),
                              ),
                            ),
                        ]),
                      ])),
                ]),
              ),
            );
          },
        ),
      ),
    );
  }
}

class GenderBadge extends StatelessWidget {
  final String gender;
  const GenderBadge({super.key, required this.gender});

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: 10,
        backgroundColor: gender == 'Female'
            ? const Color(0xFFFF5C93)
            : const Color(0xFF00CFE8),
        child: Icon(gender == 'Female' ? Icons.female : Icons.male,
            size: 15, color: Colors.white),
      );
}

// Purani VipScreen hata di gayi. Agar koi doosri file ab bhi VipScreen use
// karti hai to ye alias usay nayi VipCenterScreen par bhej deta hai.
class VipScreen extends VipCenterScreen {
  const VipScreen({super.key, required super.svip});
}

/// Recharge Agency (coin seller portal): seller apne stock se kisi user ki
/// ID daal kar uske wallet mein coins bhejta hai.
class RechargeAgencyPage extends StatefulWidget {
  const RechargeAgencyPage({super.key});

  @override
  State<RechargeAgencyPage> createState() => _RechargeAgencyPageState();
}

class _RechargeAgencyPageState extends State<RechargeAgencyPage> {
  final _idCtrl = TextEditingController();
  final _amtCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _idCtrl.dispose();
    _amtCtrl.dispose();
    super.dispose();
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _editPhone(String current) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    var value = current;
    final result = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Edit WhatsApp Number'),
        content: TextFormField(
          initialValue: current,
          onChanged: (v) => value = v,
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
            LengthLimitingTextInputFormatter(20),
          ],
          decoration: const InputDecoration(hintText: '+92 3XXXXXXXXX'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, value.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (result == null || !mounted) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set({'sellerPhone': result}, SetOptions(merge: true));
      if (mounted) _toast('Number saved');
    } catch (e) {
      if (mounted) _toast('Save failed: $e');
    }
  }

  static const _gold = Color(0xFFFFC83D);
  static const _panel = Color(0xE63D0710);
  String? _foundName; // Confirm ke baad user ka naam

  Future<void> _confirmUser() async {
    final id = int.tryParse(_idCtrl.text.trim());
    if (id == null) return _toast('Enter a valid user ID');
    try {
      final q = await FirebaseFirestore.instance
          .collection('users')
          .where('displayId', isEqualTo: id)
          .limit(1)
          .get();
      if (!mounted || _idCtrl.text.trim() != '$id') return;
      if (q.docs.isEmpty) {
        setState(() => _foundName = null);
        return _toast('User not found');
      }
      final n = (q.docs.first.data()['name'] ?? '').toString().trim();
      setState(() => _foundName = n.isEmpty ? 'ID $id' : n);
    } catch (e) {
      if (mounted) _toast('Failed: $e');
    }
  }

  /// Apne portal ke coins doosre Coin Seller ke portal mein bhejna.
  Future<void> _transfer() async {
    final me = FirebaseAuth.instance.currentUser;
    if (me == null) return;
    var idText = '';
    var amtText = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Transfer to Coin Seller'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              keyboardType: TextInputType.number,
              onChanged: (v) => idText = v,
              decoration: const InputDecoration(labelText: 'Seller ID')),
          TextField(
              keyboardType: TextInputType.number,
              onChanged: (v) => amtText = v,
              decoration: const InputDecoration(labelText: 'Coins')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Transfer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final id = int.tryParse(idText.trim());
    final amount = int.tryParse(amtText.trim());
    if (id == null || amount == null || amount <= 0) {
      return _toast('Enter a valid ID and amount');
    }
    setState(() => _busy = true);
    try {
      final db = FirebaseFirestore.instance;
      final q = await db
          .collection('users')
          .where('displayId', isEqualTo: id)
          .limit(1)
          .get();
      if (!mounted) return;
      if (q.docs.isEmpty) return _toast('User not found');
      if (q.docs.first.id == me.uid) return _toast('This is your own ID');
      if (q.docs.first.data()['isCoinSeller'] != true) {
        return _toast('This user is not a Coin Seller');
      }
      final target = q.docs.first.reference;
      final myRef = db.collection('users').doc(me.uid);
      await db.runTransaction((tx) async {
        final snap = await tx.get(myRef);
        final stock = ((snap.data()?['sellerCoins'] ?? 0) as num).toInt();
        if (stock < amount) throw Exception('not_enough');
        tx.update(myRef, {
          'sellerCoins': FieldValue.increment(-amount),
          'lastTransferTo': target.id,
        });
        tx.update(target, {'sellerCoins': FieldValue.increment(amount)});
        tx.set(myRef.collection('seller_records').doc(), {
          'amount': -amount,
          'note': 'Transfer to seller ID $id',
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
      if (mounted) _toast('Transferred $amount coins to ID $id');
    } catch (e) {
      if (mounted) {
        _toast(e.toString().contains('not_enough')
            ? 'Not enough coins in your portal'
            : 'Failed: $e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showRecords(CollectionReference<Map<String, dynamic>> ref) {
    final stream =
        ref.orderBy('createdAt', descending: true).limit(50).snapshots();
    showModalBottomSheet(
      context: context,
      builder: (_) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) return const Center(child: Text('No records yet'));
          return ListView(children: [
            for (final d in docs)
              ListTile(
                title: Text('${d.data()['note'] ?? ''}'),
                trailing: Text('${d.data()['amount'] ?? 0}'),
              ),
          ]);
        },
      ),
    );
  }

  Widget _box(Widget child) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _gold),
        ),
        child: child,
      );

  Widget _goldButton(String text, VoidCallback? onTap) => FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: _gold,
          foregroundColor: const Color(0xFF003509),
          disabledBackgroundColor: const Color(0x55FFC83D),
          minimumSize: const Size(0, 48),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: onTap,
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800)),
      );

  InputDecoration _field(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white54),
        filled: true,
        fillColor: const Color(0xFF22040A),
        enabledBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Color(0x88FFC83D))),
        disabledBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Color(0x44FFC83D))),
        focusedBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: _gold)),
      );

  Future<void> _send() async {
    final me = FirebaseAuth.instance.currentUser;
    if (me == null) return;
    final id = int.tryParse(_idCtrl.text.trim());
    final amount = int.tryParse(_amtCtrl.text.trim());
    if (id == null) {
      _toast('Enter a valid user ID');
      return;
    }
    if (amount == null || amount <= 0) {
      _toast('Enter a valid amount');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);

    final db = FirebaseFirestore.instance;
    try {
      // 1) user ko ID se dhoondho
      final q = await db
          .collection('users')
          .where('displayId', isEqualTo: id)
          .limit(1)
          .get();
      if (q.docs.isEmpty) {
        _toast('User not found');
        return;
      }
      final target = q.docs.first.reference;
      final targetName = ((q.docs.first.data()['name'] ?? '') as String).trim();
      if (target.id == me.uid) {
        _toast('You cannot send coins to yourself');
        return;
      }

      // 2) tasdeeq
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Confirm'),
          content: Text(
              'Send $amount coins to ${targetName.isEmpty ? 'ID $id' : targetName} (ID $id)?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Send')),
          ],
        ),
      );
      if (ok != true) return;

      // 3) stock se coins kaato, user ke wallet mein daalo
      final myRef = db.collection('users').doc(me.uid);
      await db.runTransaction((tx) async {
        final mySnap = await tx.get(myRef);
        final stock = ((mySnap.data()?['sellerCoins'] ?? 0) as num).toInt();
        if (stock < amount) throw Exception('not_enough');

        tx.update(myRef, {
          'sellerCoins': FieldValue.increment(-amount),
          'lastTransferTo': target.id,
        });
        tx.update(target, {'coins': FieldValue.increment(amount)});
        tx.set(myRef.collection('seller_records').doc(), {
          'amount': -amount,
          'note': 'Sent to ID $id',
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.set(target.collection('coin_records').doc(), {
          'amount': amount,
          'note': 'Recharge from agency',
          'from': me.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
      });

      _idCtrl.clear();
      _amtCtrl.clear();
      if (mounted) setState(() => _foundName = null);
      _toast('Sent $amount coins to ID $id');
    } catch (e) {
      debugPrint('RECHARGE ERROR: $e');
      _toast(e.toString().contains('not_enough')
          ? 'Not enough coins in your portal'
          : 'Failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Recharge Agency')),
        body: const Center(child: Text('Please login')),
      );
    }
    final userRef = FirebaseFirestore.instance.collection('users').doc(uid);

    return Scaffold(
      backgroundColor: const Color(0xFF160205),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text('Recharge Agency'),
        actions: [
          IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () {
                setState(() {});
                _toast('Updated');
              }),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          image: DecorationImage(
              image: AssetImage('agency_bg.png'), fit: BoxFit.cover),
        ),
        child: SafeArea(
          child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: userRef.snapshots(),
            builder: (context, snap) {
              final m = snap.data?.data() ?? {};
              final stock = ((m['sellerCoins'] ?? 0) as num).toInt();
              final phone = (m['sellerPhone'] ?? '').toString();
              final name = (m['name'] ?? m['displayName'] ?? 'User').toString();
              final photo = (m['photoUrl'] ?? m['photoURL'] ?? '').toString();
              final hasPhoto = photo.startsWith('http');
              return ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  _box(Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('My coins',
                              style: TextStyle(color: Colors.white70)),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Image.asset('coin.png', width: 30, height: 30),
                              const SizedBox(width: 8),
                              Text('$stock',
                                  style: const TextStyle(
                                      color: _gold,
                                      fontSize: 30,
                                      fontWeight: FontWeight.w900)),
                            ]),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _goldButton('Recharge',
                        () => _toast('Stock ke liye admin se rabta karein')),
                  ])),
                  _box(Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Expanded(
                          child: TextField(
                            controller: _idCtrl,
                            enabled: !_busy,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(color: Colors.white),
                            onChanged: (_) {
                              if (_foundName != null) {
                                setState(() => _foundName = null);
                              }
                            },
                            decoration: _field('Enter user ID'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _goldButton('Confirm', _busy ? null : _confirmUser),
                      ]),
                      const SizedBox(height: 10),
                      Text(
                          _foundName == null
                              ? 'Amount'
                              : 'Amount (to $_foundName)',
                          style: const TextStyle(
                              color: _gold, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _amtCtrl,
                        enabled: _foundName != null && !_busy,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: _field(_foundName == null
                            ? 'Pehle user ID confirm karein'
                            : 'Coins to send'),
                      ),
                      const SizedBox(height: 14),
                      _goldButton('Recharge Now',
                          _foundName == null || _busy ? null : _send),
                    ],
                  )),
                  _box(Row(children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: _gold,
                      child: CircleAvatar(
                        radius: 27,
                        backgroundImage: hasPhoto ? NetworkImage(photo) : null,
                        child: hasPhoto ? null : const Icon(Icons.person),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: _gold,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold)),
                          Text('ID:${m['displayId'] ?? ''}',
                              style: const TextStyle(color: Colors.white70)),
                          Text(
                              'Phone Number: ${phone.isEmpty ? 'No number yet' : phone}',
                              style: const TextStyle(color: Colors.white70)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_square, color: Colors.white),
                      onPressed: snap.hasData ? () => _editPhone(phone) : null,
                    ),
                  ])),
                  Row(children: [
                    Expanded(
                        child: _goldButton(
                            'Record',
                            () => _showRecords(
                                userRef.collection('seller_records')))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _goldButton(
                            'Transfer', _busy ? null : _transfer)),
                  ]),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Setting page (purple style) with Logout.
/// PNG: row_connection / row_language / row_account_security / row_feedback /
/// row_about_us / logout_button  (pubspec.yaml mein likhi hui hain).
class SettingPage extends StatelessWidget {
  const SettingPage({super.key});

  static const _ink = Color(0xFF4A2A5C);

  Future<void> _logout(BuildContext context) async {
    await GoogleSignIn().signOut();
    await FirebaseAuth.instance.signOut();
    if (context.mounted) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    void go(String title, {Widget? page}) => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => page ?? PlaceholderPage(title: title)));

    // (png, code icon, title, onTap)
    final rows = <(String, IconData, String, VoidCallback)>[
      ('row_connection.png', Icons.hub_outlined, 'Connection',
          () => go('Connection')),
      ('row_language.png', Icons.language, 'Language', () => go('Language')),
      // Account Security mein purana "Set ID password" khulta hai
      (
        'row_account_security.png',
        Icons.verified_user_outlined,
        'Account Security',
        () => go('Account Security', page: const SetPasswordScreen())
      ),
      ('row_feedback.png', Icons.chat_bubble_outline, 'Feedback',
          () => go('Feedback')),
      ('row_about_us.png', Icons.info_outline, 'About Us',
          () => go('About Us')),
    ];

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: const Color(0xFFFFF7FF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, size: 36, color: _ink),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Setting',
            style: TextStyle(
                color: _ink, fontSize: 24, fontWeight: FontWeight.w500)),
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFA16CFF), Color(0xFFF3D6FF), Color(0xFFFFF7FF)],
            stops: [0.0, 0.22, 0.5],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, kToolbarHeight + 8, 16, 24),
            children: [
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: const Color(0xFFEBDDF5)),
                ),
                child: Column(children: [
                  for (int i = 0; i < rows.length; i++) ...[
                    _SettingRow(
                      asset: rows[i].$1,
                      icon: rows[i].$2,
                      title: rows[i].$3,
                      onTap: rows[i].$4,
                    ),
                    if (i != rows.length - 1)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Divider(
                            height: 1, thickness: 1, color: Color(0xFFEBDDF5)),
                      ),
                  ],
                ]),
              ),
              const SizedBox(height: 28),
              _LogoutButton(onTap: () => _logout(context)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ek row. PNG poori row (lambi tasveer) ho to wohi dikhti hai, sirf chhota
/// icon ho to uske saath naam aur teer code se banta hai. PNG na mile to
/// code wala icon dikhta hai.
class _SettingRow extends StatefulWidget {
  final String asset;
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  const _SettingRow({
    required this.asset,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  State<_SettingRow> createState() => _SettingRowState();
}

class _SettingRowState extends State<_SettingRow> {
  double? _aspect; // chaurai / unchai, PNG load hone ke baad

  @override
  void initState() {
    super.initState();
    final stream =
        AssetImage(widget.asset).resolve(const ImageConfiguration());
    late ImageStreamListener l;
    l = ImageStreamListener((info, _) {
      if (mounted) {
        setState(() => _aspect = info.image.width / info.image.height);
      }
      stream.removeListener(l);
    }, onError: (_, __) {
      stream.removeListener(l);
    });
    stream.addListener(l);
  }

  static const _ink = Color(0xFF4A2A5C);
  static const _purple = Color(0xFF6A1FB5);

  @override
  Widget build(BuildContext context) {
    // 1) poori row wali PNG
    if (_aspect != null && _aspect! > 2.2) {
      return InkWell(
        onTap: widget.onTap,
        child: Image.asset(widget.asset,
            width: double.infinity, fit: BoxFit.fitWidth),
      );
    }
    // 2) chhota icon (PNG ya code wala) + naam + teer
    return InkWell(
      onTap: widget.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFF8F5FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: _aspect == null
                ? Icon(widget.icon, color: _purple, size: 26)
                : Padding(
                    padding: const EdgeInsets.all(8),
                    child: Image.asset(widget.asset, fit: BoxFit.contain),
                  ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(widget.title,
                style: const TextStyle(
                    color: _ink, fontSize: 19, fontWeight: FontWeight.w500)),
          ),
          const Icon(Icons.chevron_right, color: Color(0xFF8E8499), size: 30),
        ]),
      ),
    );
  }
}

/// LogOut bator: logout_button.png dikhta hai, na mile to code wala bator.
class _LogoutButton extends StatelessWidget {
  final VoidCallback onTap;
  const _LogoutButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Image.asset(
        'logout_button.png',
        width: double.infinity,
        fit: BoxFit.fitWidth,
        errorBuilder: (_, __, ___) => Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: const LinearGradient(
                colors: [Color(0xFFF2619F), Color(0xFFE8963F)]),
          ),
          child: const Text('LogOut',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}

/// Temporary page for buttons that are not built yet.
class PlaceholderPage extends StatelessWidget {
  final String title;
  const PlaceholderPage({super.key, required this.title});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(child: Text('$title - coming soon')),
      );
}
