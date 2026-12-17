import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'profile_screen.dart';

// ---------------------------------------------------------------------------
// Kisi bhi dusre user ka profile dekhne ke liye.
//
// Room mein user par PEHLI dafa tap  -> showUserCard(context, uid)
//   (neeche se chota profile card khulta hai)
// Card par DOBARA tap               -> poora UserFullProfilePage khulta hai
//
// uid = us user ka Firebase uid (users/{uid} document ka id).
// ---------------------------------------------------------------------------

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

VipTier? _tierOf(Map<String, dynamic> d) {
  DateTime? t(String k) {
    final v = d[k];
    return v is Timestamp ? v.toDate() : null;
  }

  bool on(DateTime? x) => x != null && x.isAfter(DateTime.now());
  int lv(String k) {
    final l = ((d[k] ?? 1) as num).toInt();
    return l < 1 ? 1 : (l > 10 ? 10 : l);
  }

  if (on(t('svipUntil'))) return VipTier(lv('svipLevel'), true);
  if (on(t('vipUntil'))) return VipTier(lv('vipLevel'), false);
  return null;
}

int _n(Map<String, dynamic> d, String k) => ((d[k] ?? 0) as num).toInt();

Widget _avatar(String photo, String name, double radius) {
  final has = photo.isNotEmpty;
  return SizedBox(
    width: radius * 2,
    height: radius * 2,
    child: CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFF8A5A0C),
      backgroundImage: has ? NetworkImage(photo) : null,
      child: has
          ? null
          : Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: TextStyle(fontSize: radius * 0.9, color: Colors.white)),
    ),
  );
}

Widget _chip(String text, Color bg, Color fg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(text,
          style: TextStyle(color: fg, fontWeight: FontWeight.bold)),
    );

Widget _stat(int n, String label, Color numColor, Color labelColor) =>
    Column(children: [
      Text('$n',
          style: TextStyle(
              fontSize: 24, fontWeight: FontWeight.bold, color: numColor)),
      Text(label, style: TextStyle(color: labelColor)),
    ]);

void _soon(BuildContext context, String what) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text('$what - coming soon')));
}

// ---------------------------------------------------------------------------
// 1) CHOTA PROFILE CARD (neeche se khulta hai)
// ---------------------------------------------------------------------------
class UserCardSheet extends StatelessWidget {
  final String uid;
  const UserCardSheet({super.key, required this.uid});

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseFirestore.instance.collection('users').doc(uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref.snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return Container(
            height: 260,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: const Center(child: CircularProgressIndicator()),
          );
        }
        final d = snap.data!.data() ?? {};
        final name = ((d['name'] ?? '') as String).trim().isEmpty
            ? 'User'
            : ((d['name'] ?? '') as String).trim();
        final photo = ((d['photoUrl'] ?? '') as String).trim();
        final country = ((d['country'] ?? '') as String).trim();
        final tier = _tierOf(d);
        final sub = tier == null ? Colors.black54 : Colors.white70;
        final avatar = _avatar(photo, name, 38);

        return GestureDetector(
          onTap: () {
            final nav = Navigator.of(context);
            nav.pop();
            nav.push(MaterialPageRoute(
                builder: (_) => UserFullProfilePage(uid: uid)));
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                        color: sub.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(2)),
                  ),
                  if (tier != null) ...[
                    TierBanner(tier: tier),
                    const SizedBox(height: 12),
                  ],
                  Row(children: [
                    tier == null
                        ? avatar
                        : VipFrame(size: 72, tier: tier, child: avatar),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: tier == null
                                      ? const Color(0xFFE0A526)
                                      : Colors.white)),
                          const SizedBox(height: 4),
                          Wrap(spacing: 6, runSpacing: 4, children: [
                            _chip('ID ${d['displayId'] ?? '...'}', Colors.blue,
                                Colors.white),
                            if (country.isNotEmpty)
                              _chip(
                                '${_flags[country] ?? '🌍'} $country',
                                tier == null
                                    ? const Color(0xFFF6F0E7)
                                    : const Color(0x33FFFFFF),
                                tier == null ? const Color(0xFF8A5A0C) : Colors.white,
                              ),
                          ]),
                        ],
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                    _stat(_n(d, 'following'), 'Following',
                        tier == null ? const Color(0xFF8A5A0C) : tier.accent, sub),
                    _stat(_n(d, 'visitors'), 'Visitors',
                        tier == null ? const Color(0xFF8A5A0C) : tier.accent, sub),
                    _stat(_n(d, 'followers'), 'Followers',
                        tier == null ? const Color(0xFF8A5A0C) : tier.accent, sub),
                  ]),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFFB82E),
                          foregroundColor: const Color(0xFF664710),
                        ),
                        onPressed: () => _soon(context, 'Follow'),
                        child: const Text('Follow',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFC2185B),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _soon(context, 'Gift'),
                        child: const Text('Gift',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Text('Tap card for full profile',
                      style: TextStyle(color: sub, fontSize: 12)),
                ],
              ),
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
class UserFullProfilePage extends StatelessWidget {
  final String uid;
  const UserFullProfilePage({super.key, required this.uid});

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseFirestore.instance.collection('users').doc(uid);
    final screenH = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: Colors.white,
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: ref.snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final d = snap.data!.data() ?? {};
          final name = ((d['name'] ?? '') as String).trim().isEmpty
              ? 'User'
              : ((d['name'] ?? '') as String).trim();
          final photo = ((d['photoUrl'] ?? '') as String).trim();
          final country = ((d['country'] ?? '') as String).trim();
          final tier = _tierOf(d);

          final Widget cover = photo.isNotEmpty
              ? Image.network(
                  photo,
                  width: double.infinity,
                  height: 400,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _coverFallback(name),
                )
              : _coverFallback(name);

          return Stack(
            children: [
              SizedBox(width: double.infinity, height: 400, child: cover),
              SingleChildScrollView(
                padding: const EdgeInsets.only(top: 350),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: screenH - 350),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(28)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFE0A526))),
                        const SizedBox(height: 8),
                        Wrap(spacing: 6, runSpacing: 4, children: [
                          _chip('ID ${d['displayId'] ?? '...'}', Colors.blue,
                              Colors.white),
                          if (country.isNotEmpty)
                            _chip('${_flags[country] ?? '🌍'} $country',
                                const Color(0xFFF6F0E7), const Color(0xFF8A5A0C)),
                          if (tier != null)
                            _chip(tier.label, tier.mid, tier.accent),
                        ]),
                        const SizedBox(height: 20),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _stat(_n(d, 'following'), 'Following',
                                  const Color(0xFF8A5A0C), Colors.grey),
                              _stat(_n(d, 'visitors'), 'Visitors',
                                  const Color(0xFF8A5A0C), Colors.grey),
                              _stat(_n(d, 'followers'), 'Followers',
                                  const Color(0xFF8A5A0C), Colors.grey),
                            ]),
                        if (tier != null) ...[
                          const SizedBox(height: 20),
                          Center(child: TierBanner(tier: tier)),
                        ],
                        const SizedBox(height: 24),
                        Row(children: [
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFFFB82E),
                                foregroundColor: const Color(0xFF664710),
                                minimumSize: const Size.fromHeight(48),
                              ),
                              onPressed: () => _soon(context, 'Follow'),
                              child: const Text('Follow',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w800)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFC2185B),
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(48),
                              ),
                              onPressed: () => _soon(context, 'Gift'),
                              child: const Text('Gift',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ]),
                      ],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: CircleAvatar(
                    backgroundColor: Colors.black38,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _coverFallback(String name) => Container(
        width: double.infinity,
        height: 400,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF725116), Color(0xFFE9B863)],
          ),
        ),
        child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
            style: const TextStyle(fontSize: 96, color: Colors.white)),
      );
}
