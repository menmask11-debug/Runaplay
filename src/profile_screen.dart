import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import 'account_login.dart';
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
                    'VIP',
                    'VIP Center',
                    const [Color(0xFF725116), Color(0xFFE9B863)],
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
        backgroundColor: const Color(0xFF8A5A0C),
        backgroundImage: hasPhoto ? NetworkImage(photoUrl!) : null,
        child: hasPhoto
            ? null
            : Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 34, color: Colors.white)),
      ),
    );
    final nameColor = tier == null ? const Color(0xFFE0A526) : Colors.white;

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
                        ? const Color(0xFFF6F0E7)
                        : const Color(0x33FFFFFF),
                    tier == null ? const Color(0xFF8A5A0C) : Colors.white,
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
                color: tier == null ? const Color(0xFF8A5A0C) : tier.accent)),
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

  Widget _tile(IconData icon, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Column(children: [
          Icon(icon, size: 44, color: const Color(0xFF8A5A0C)),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _gridItem(IconData icon, String label, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
              color: const Color(0xFFF1F1F4),
              borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.all(6),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 30, color: const Color(0xFF8A5A0C)),
            const SizedBox(height: 6),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(fontSize: 12, color: Colors.black54)),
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
  late final TextEditingController _nameCtrl =
      TextEditingController(text: widget.name);
  late String _country = widget.country;
  File? _picked;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pick() async {
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 80,
      );
      if (x != null) setState(() => _picked = File(x.path));
    } catch (_) {
      _toast('Could not open gallery');
    }
  }

  /// Tasveer Cloudinary par upload karta hai aur https link wapas deta hai.
  Future<String?> _uploadToCloudinary(File file) async {
    try {
      final uri = Uri.parse(
          'https://api.cloudinary.com/v1_1/umohbbwi/image/upload');
      final request = http.MultipartRequest('POST', uri)
        ..fields['upload_preset'] = 'runaplay_profiles'
        ..files.add(await http.MultipartFile.fromPath('file', file.path));
      final response = await request.send();
      final body = await response.stream.bytesToString();
      if (response.statusCode == 200) {
        return jsonDecode(body)['secure_url'] as String;
      }
      debugPrint('Cloudinary error: $body');
    } catch (e) {
      debugPrint('Cloudinary exception: $e');
    }
    return null;
  }

  Future<void> _save() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final newName = _nameCtrl.text.trim();
    if (newName.isEmpty) {
      _toast('Name cannot be empty');
      return;
    }
    if (newName.length > 20) {
      _toast('Name can be at most 20 characters');
      return;
    }

    setState(() => _saving = true);

    // 1) tasveer upload (Cloudinary)
    String? newPhotoUrl;
    if (_picked != null) {
      newPhotoUrl = await _uploadToCloudinary(_picked!);
      if (newPhotoUrl == null) {
        if (mounted) {
          setState(() => _saving = false);
          _toast('Photo upload failed. Please try again.');
        }
        return;
      }
    }

    // 2) Firestore mein save (region ka ek baar wala rule yahin lagta hai)
    final userRef =
        FirebaseFirestore.instance.collection('users').doc(user.uid);
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(userRef);
        final data = snap.data() ?? {};
        final stored = ((data['country'] ?? '') as String).trim();
        final locked = data['countryChanged'] == true;

        final update = <String, dynamic>{'name': newName};
        if (newPhotoUrl != null) update['photoUrl'] = newPhotoUrl;

        if (_country.isNotEmpty && _country != stored) {
          if (locked) throw Exception('region_locked');
          update['country'] = _country;
          // pehli dafa region chunna "change" nahi ginta; uske baad badalna
          // ek change hai aur region lock ho jata hai.
          if (stored.isNotEmpty) update['countryChanged'] = true;
        }
        tx.set(userRef, update, SetOptions(merge: true));
      });
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _toast(e.toString().contains('region_locked')
            ? 'Region can no longer be changed'
            : 'Save failed. Try again.');
      }
      return;
    }

    // 3) Firebase Auth profile bhi update (zaroori nahi, fail ho to chalega)
    try {
      await user.updateDisplayName(newName);
      if (newPhotoUrl != null) await user.updatePhotoURL(newPhotoUrl);
    } catch (_) {}

    if (!mounted) return;
    _toast('Profile updated');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final hasNet = (widget.photoUrl ?? '').isNotEmpty;
    ImageProvider? img;
    if (_picked != null) {
      img = FileImage(_picked!);
    } else if (hasNet) {
      img = NetworkImage(widget.photoUrl!);
    }
    final initial = widget.name.isNotEmpty ? widget.name[0].toUpperCase() : '?';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save',
                    style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: GestureDetector(
              onTap: _saving ? null : _pick,
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 56,
                    backgroundColor: const Color(0xFF8A5A0C),
                    backgroundImage: img,
                    child: img == null
                        ? Text(initial,
                            style: const TextStyle(
                                fontSize: 44, color: Colors.white))
                        : null,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                          shape: BoxShape.circle, color: Color(0xFFFFB82E)),
                      child: const Icon(Icons.camera_alt,
                          size: 18, color: Color(0xFF664710)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text('Tap to change photo',
                style: TextStyle(color: Colors.black54, fontSize: 12)),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _nameCtrl,
            maxLength: 20,
            decoration: const InputDecoration(
              labelText: 'Name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _kRegionFlags.containsKey(_country) ? _country : null,
            decoration: const InputDecoration(
              labelText: 'Region',
              border: OutlineInputBorder(),
            ),
            hint: const Text('Select region'),
            items: [
              for (final e in _kRegionFlags.entries)
                DropdownMenuItem(
                  value: e.key,
                  child: Text('${e.value}  ${e.key}'),
                ),
            ],
            onChanged: widget.countryLocked || _saving
                ? null
                : (v) => setState(() => _country = v ?? _country),
          ),
          const SizedBox(height: 8),
          Text(
            widget.countryLocked
                ? 'Your region is locked. It can only be changed by the admin.'
                : (widget.country.isEmpty
                    ? 'Choose your region. After that you can change it only once.'
                    : 'You can change your region only once. After that it is locked.'),
            style: TextStyle(
              fontSize: 12,
              color: widget.countryLocked ? Colors.redAccent : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// VIP / SVIP CENTER SCREEN
// ---------------------------------------------------------------------------
class VipScreen extends StatefulWidget {
  final bool svip;
  const VipScreen({super.key, required this.svip});

  @override
  State<VipScreen> createState() => _VipScreenState();
}

class _VipScreenState extends State<VipScreen> {
  bool _busy = false;
  bool _init = false;
  int _sel = 1;

  String get _name => widget.svip ? 'SVIP' : 'VIP';
  String get _untilField => widget.svip ? 'svipUntil' : 'vipUntil';
  String get _levelField => widget.svip ? 'svipLevel' : 'vipLevel';
  int _price(int l) => (widget.svip ? kSvipBasePrice : kVipBasePrice) * l;

  String _fmt(DateTime t) =>
      '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';

  Future<void> _buy(int sel) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final price = _price(sel);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Buy $_name$sel'),
        content: Text('$price coins for $kVipDays days. Continue?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Buy')),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    final ref = FirebaseFirestore.instance.collection('users').doc(uid);
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(ref);
        final data = snap.data() ?? {};
        final coins = ((data['coins'] ?? 0) as num).toInt();
        if (coins < price) throw Exception('Not enough coins');

        final now = DateTime.now();
        final old = data[_untilField];
        final oldActive = old is Timestamp && old.toDate().isAfter(now);
        final storedLevel = ((data[_levelField] ?? 0) as num).toInt();
        final curLevel = oldActive ? _clampLevel(storedLevel) : 0;
        if (sel < curLevel) throw Exception('Higher level active');

        var base = now;
        if (sel == curLevel && oldActive) base = old.toDate();
        final until = base.add(const Duration(days: kVipDays));

        tx.update(ref, {
          'coins': FieldValue.increment(-price),
          _untilField: Timestamp.fromDate(until),
          _levelField: sel,
        });
        tx.set(ref.collection('coin_records').doc(), {
          'amount': -price,
          'note': '$_name$sel $kVipDays days',
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$_name$sel activated!')),
        );
      }
    } catch (e) {
      if (mounted) {
        final s = e.toString();
        final msg = s.contains('Not enough coins')
            ? 'Not enough coins'
            : s.contains('Higher level active')
                ? 'You already have a higher level'
                : 'Purchase failed. Try again.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _preview(VipTier tier) {
    final user = FirebaseAuth.instance.currentUser;
    final photo = user?.photoURL ?? '';
    final nm = user?.displayName ?? 'User';
    final avatar = SizedBox(
      width: 72,
      height: 72,
      child: CircleAvatar(
        radius: 36,
        backgroundColor: const Color(0xFF8A5A0C),
        backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
        child: photo.isNotEmpty
            ? null
            : Text(nm.isNotEmpty ? nm[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 32, color: Colors.white)),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tier.dark, tier.mid],
        ),
        border: Border.all(color: tier.accent.withOpacity(0.7), width: 1.5),
      ),
      child: Column(children: [
        TierBanner(tier: tier),
        const SizedBox(height: 12),
        Row(children: [
          VipFrame(size: 72, tier: tier, child: avatar),
          const SizedBox(width: 10),
          Expanded(
            child: Text(nm,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white)),
          ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: const Color(0xFF2E1F06),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: Colors.white,
        title: Text('$_name Center',
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: uid == null
          ? const Center(
              child: Text('Please login',
                  style: TextStyle(color: Colors.white70)))
          : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .snapshots(),
              builder: (context, snap) {
                final d = snap.data?.data() ?? {};
                final coins = ((d['coins'] ?? 0) as num).toInt();
                final v = d[_untilField];
                final until = v is Timestamp ? v.toDate() : null;
                final active = until != null && until.isAfter(DateTime.now());
                final stored = ((d[_levelField] ?? 0) as num).toInt();
                final cur = active ? _clampLevel(stored) : 0;

                if (!_init) {
                  _sel = cur > 0 ? cur : 1;
                  _init = true;
                }

                final tier = VipTier(_sel, widget.svip);
                final price = _price(_sel);

                String btn;
                VoidCallback? onTap;
                if (_sel < cur) {
                  btn = 'You have a higher level';
                  onTap = null;
                } else if (_sel == cur) {
                  btn = 'Extend $kVipDays days  ·  $price coins';
                  onTap = () => _buy(_sel);
                } else {
                  btn = 'Buy $_name$_sel  ·  $price coins';
                  onTap = () => _buy(_sel);
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    Text(
                      active
                          ? 'Your level: $_name$cur  ·  until ${_fmt(until)}'
                          : 'Not active',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    _preview(tier),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 48,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: 10,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final lv = i + 1;
                          final t = VipTier(lv, widget.svip);
                          final sel = lv == _sel;
                          return GestureDetector(
                            onTap: () => setState(() => _sel = lv),
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                gradient: sel
                                    ? LinearGradient(
                                        colors: [t.accent, t.mid])
                                    : null,
                                color: sel ? null : const Color(0x33FFFFFF),
                                border: lv == cur
                                    ? Border.all(color: t.accent, width: 2)
                                    : null,
                              ),
                              child: Text(
                                '$_name$lv',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: sel ? Colors.white : Colors.white70,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: const Color(0x22FFFFFF),
                        border: Border.all(color: const Color(0x55FFD23F)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$_name$_sel benefits',
                              style: const TextStyle(
                                  color: Color(0xFFFFE27A),
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 10),
                          for (final b in [
                            '${tier.label} badge and banner on your profile',
                            'Level $_sel avatar frame',
                            'Level $_sel profile card',
                          ])
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 4),
                              child: Row(children: [
                                const Icon(Icons.check_circle,
                                    size: 18, color: Color(0xFF5CE08A)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(b,
                                      style: const TextStyle(
                                          color: Colors.white)),
                                ),
                              ]),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('Your coins: $coins',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFFB82E),
                          foregroundColor: const Color(0xFF664710),
                        ),
                        onPressed: _busy ? null : onTap,
                        child: _busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : Text(btn,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16)),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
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

        tx.update(myRef, {'sellerCoins': FieldValue.increment(-amount)});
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
      appBar: AppBar(title: const Text('Recharge Agency')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: userRef.snapshots(),
            builder: (context, snap) {
              final stock =
                  ((snap.data?.data()?['sellerCoins'] ?? 0) as num).toInt();
              return Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                      colors: [Color(0xFF725116), Color(0xFFE9B863)]),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Coins in your portal',
                        style: TextStyle(color: Colors.white70)),
                    const SizedBox(height: 6),
                    Text('$stock',
                        style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.bold,
                            color: Colors.amber)),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _idCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'User ID',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amtCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Coins to send',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFFB82E),
                foregroundColor: const Color(0xFF664710),
              ),
              onPressed: _busy ? null : _send,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Send coins',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
          ),
          const SizedBox(height: 24),
          const Text('Recent',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: userRef
                .collection('seller_records')
                .orderBy('createdAt', descending: true)
                .limit(20)
                .snapshots(),
            builder: (context, snap) {
              final docs = snap.data?.docs ?? [];
              if (docs.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('No records yet',
                      style: TextStyle(color: Colors.black54)),
                );
              }
              return Column(
                children: [
                  for (final d in docs)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${d.data()['note'] ?? ''}'),
                      trailing: Text(
                        '${((d.data()['amount'] ?? 0) as num) > 0 ? '+' : ''}${d.data()['amount'] ?? 0}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: ((d.data()['amount'] ?? 0) as num) >= 0
                              ? Colors.green
                              : Colors.redAccent,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Setting page with Sign out.
class SettingPage extends StatelessWidget {
  const SettingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Setting')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Set ID password'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SetPasswordScreen())),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
          onPressed: () async {
            await GoogleSignIn().signOut();
            await FirebaseAuth.instance.signOut();
            if (context.mounted) {
              Navigator.of(context).popUntil((r) => r.isFirst);
            }
          },
        ),
        ]),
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
