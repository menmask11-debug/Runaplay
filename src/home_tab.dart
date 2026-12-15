import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'daily_checkin_dialog.dart';
import 'room.dart';
import 'quick_screens.dart';

const List<Map<String, String>> _kCountries = [
  {'name': 'ALL', 'flag': '🌍'},
  {'name': 'Pakistan', 'flag': '🇵🇰'},
  {'name': 'India', 'flag': '🇮🇳'},
  {'name': 'Bangladesh', 'flag': '🇧🇩'},
  {'name': 'Philippines', 'flag': '🇵🇭'},
  {'name': 'Myanmar', 'flag': '🇲🇲'},
];

String _flagOf(String country) {
  for (final c in _kCountries) {
    if (c['name'] == country) return c['flag']!;
  }
  return '🌍';
}

const List<List<Color>> _cardGradients = [
  [Color(0xFF7B1FA2), Color(0xFF311B92)],
  [Color(0xFFAD1457), Color(0xFF4A148C)],
  [Color(0xFF00695C), Color(0xFF1A237E)],
  [Color(0xFFEF6C00), Color(0xFF6A1B9A)],
];

// ---------------------------------------------------------------------------
// HOME TAB
// ---------------------------------------------------------------------------
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  String _country = 'ALL';

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _roomsStream =
      FirebaseFirestore.instance
          .collection('rooms')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .snapshots();

  @override
  void initState() {
    super.initState();
    // 7 Day Check-In: ہوم کھلنے کے بعد دن میں ایک بار دکھے گا
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowCheckIn());
  }

  String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _maybeShowCheckIn() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
    try {
      final snap = await ref.get();
      final data = snap.data() ?? <String, dynamic>{};
      final last = (data['lastCheckInDate'] ?? '') as String;
      final streak = ((data['checkInStreak'] ?? 0) as num).toInt();

      final now = DateTime.now();
      final today = _dayKey(now);
      final yesterday = _dayKey(DateTime(now.year, now.month, now.day - 1));

      // آج پہلے ہی لے چکے ہیں تو پاپ اپ نہ دکھائیں
      if (last == today) return;

      // کل لیا تھا تو اگلا دن، ورنہ دوبارہ دن 1 سے
      final day = (last == yesterday && streak >= 1 && streak < 7)
          ? streak + 1
          : 1;

      if (!mounted) return;
      await showDailyCheckIn(
        context,
        currentDay: day,
        onReceive: (d) async {
          await ref.set({
            'checkInStreak': d,
            'lastCheckInDate': today,
          }, SetOptions(merge: true));
          // TODO: یہاں انعام (سکے / VIP دن) اپنے والٹ میں جمع کرنے کا کوڈ لگائیں
        },
      );
    } catch (_) {
      // خرابی ہو تو ہوم اسکرین پر کوئی اثر نہیں پڑنا چاہیے
    }
  }

  bool _opening = false;

  // مائیک بٹن: یوزر کا اپنا روم کھولے۔ نہ ہو تو ایک بار خود بنا دے۔
  Future<void> _openMyRoom() async {
    if (_opening) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => _opening = true);
    try {
      final rooms = FirebaseFirestore.instance.collection('rooms');
      // پہلے دیکھیں اس یوزر کا روم پہلے سے موجود ہے یا نہیں
      final existing =
          await rooms.where('hostId', isEqualTo: user.uid).limit(1).get();

      String roomId;
      String title;
      Map<String, dynamic> roomData;
      if (existing.docs.isNotEmpty) {
        final doc = existing.docs.first;
        roomId = doc.id;
        roomData = Map<String, dynamic>.from(doc.data());
        title = ((doc.data()['title'] ?? '') as String).trim();
        if (title.isEmpty) title = 'My Room';
      } else {
        final name = (user.displayName ?? '').trim();
        title = name.isEmpty ? 'My Room' : "$name's Room";
        roomId = user.uid; // ہر یوزر کا ایک ہی روم
        roomData = {
          'title': title,
          'country': _country == 'ALL' ? 'Pakistan' : _country,
          'imageUrl': '',
          'listeners': 0,
          'hostId': user.uid,
          'hostName': user.displayName ?? 'Host',
          'createdAt': FieldValue.serverTimestamp(),
        };
        await rooms.doc(roomId).set(roomData);
      }

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              RoomScreen(roomId: roomId, title: title, hostId: user.uid),
        ),
      );

      // روم سے واپس آنے پر: روم کھلا رہے۔ اگر روم سے نکلتے وقت وہ
      // ڈیلیٹ ہو گیا ہو تو اسی ڈیٹا کے ساتھ دوبارہ بحال کر دیں۔
      try {
        final ref = rooms.doc(roomId);
        final after = await ref.get();
        if (!after.exists) {
          await ref.set(roomData);
        } else {
          await ref.set({
            'lastLeftAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      } catch (_) {}
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Room error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF12062E),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFFFFB82E),
        foregroundColor: const Color(0xFF3B1480),
        onPressed: _openMyRoom,
        child: _opening
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const Icon(Icons.mic_rounded, size: 28),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4A1A9A), Color(0xFF1E0B4A), Color(0xFF12062E)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Upar ka header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
                child: Row(
                  children: [
                    ShaderMask(
                      shaderCallback: (r) => const LinearGradient(
                        colors: [Color(0xFFFFF3B8), Color(0xFFFFB82E)],
                      ).createShader(r),
                      child: const Text(
                        'RunaPlay',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0x33FFFFFF),
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.search, color: Colors.white),
                        onPressed: () =>
                            ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Search coming soon')),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _roomsStream,
                  builder: (context, snap) {
                    return CustomScrollView(
                      slivers: [
                        const SliverToBoxAdapter(child: _BannerSlider()),
                        SliverToBoxAdapter(child: _buildChips()),
                        const SliverToBoxAdapter(child: _QuickCards()),
                        ..._buildRooms(snap),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChips() {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        itemCount: _kCountries.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final c = _kCountries[i];
          final selected = _country == c['name'];
          return GestureDetector(
            onTap: () => setState(() => _country = c['name']!),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: selected
                    ? const LinearGradient(
                        colors: [Color(0xFFFFE27A), Color(0xFFF0A010)])
                    : null,
                color: selected ? null : const Color(0x33FFFFFF),
              ),
              child: Text(
                '${c['flag']}  ${c['name']}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selected ? const Color(0xFF3B1480) : Colors.white,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildRooms(
      AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snap) {
    if (snap.hasError) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Error: ${snap.error}'),
          ),
        ),
      ];
    }
    if (!snap.hasData) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ];
    }
    final docs = snap.data!.docs.where((d) {
      if (_country == 'ALL') return true;
      return (d.data()['country'] ?? '') == _country;
    }).toList();

    if (docs.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(40),
            child: Center(
              child: Text(
                'No rooms yet. Tap the mic to start yours.',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.88,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, i) {
              final d = docs[i].data();
              final title = (d['title'] ?? '') as String;
              return _RoomCard(
                title: title,
                country: (d['country'] ?? '') as String,
                imageUrl: (d['imageUrl'] ?? '') as String,
                listeners: ((d['listeners'] ?? 0) as num).toInt(),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RoomScreen(
                      roomId: docs[i].id,
                      title: title,
                      hostId: (d['hostId'] ?? '') as String,
                    ),
                  ),
                ),
              );
            },
            childCount: docs.length,
          ),
        ),
      ),
    ];
  }
}

// ---------------------------------------------------------------------------
// BANNER SLIDER (khud chalne wala, tap par link khulta hai)
// ---------------------------------------------------------------------------
class _BannerData {
  final String title;
  final String subtitle;
  final String imageUrl;
  final String link;
  final List<Color> colors;
  final IconData icon;

  const _BannerData({
    required this.title,
    required this.subtitle,
    this.imageUrl = '',
    this.link = '',
    this.colors = const [Color(0xFF7B1FA2), Color(0xFF311B92)],
    this.icon = Icons.celebration,
  });
}

const List<_BannerData> _defaultBanners = [
  _BannerData(
    title: 'Welcome to RunaPlay',
    subtitle: 'Live voice rooms with friends',
    colors: [Color(0xFF7B1FA2), Color(0xFF311B92)],
    icon: Icons.headphones_rounded,
  ),
  _BannerData(
    title: 'Weekly Star',
    subtitle: 'Send gifts and climb the rank',
    colors: [Color(0xFFEF6C00), Color(0xFF6A1B9A)],
    icon: Icons.star_rounded,
  ),
  _BannerData(
    title: 'Invite Friends',
    subtitle: 'Create a room and talk together',
    colors: [Color(0xFF00897B), Color(0xFF1A237E)],
    icon: Icons.group_add_rounded,
  ),
];

class _BannerSlider extends StatefulWidget {
  const _BannerSlider();

  @override
  State<_BannerSlider> createState() => _BannerSliderState();
}

class _BannerSliderState extends State<_BannerSlider> {
  final PageController _ctrl = PageController(viewportFraction: 0.94);
  Timer? _timer;
  int _page = 0;
  int _count = _defaultBanners.length;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_ctrl.hasClients || _count < 2) return;
      _ctrl.animateToPage(
        (_page + 1) % _count,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _open(String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    } catch (_) {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      // Admin panel ke 'banners' mein imageUrl ho to wahi dikhenge.
      // Subtitle mein http link ho to banner par tap se wo khulega.
      stream: FirebaseFirestore.instance.collection('banners').snapshots(),
      builder: (context, snap) {
        var items = <_BannerData>[];
        if (snap.hasData) {
          final docs = snap.data!.docs.toList()
            ..sort((a, b) => ((a.data()['order'] ?? 0) as num)
                .compareTo((b.data()['order'] ?? 0) as num));
          for (final d in docs) {
            final m = d.data();
            if (m['active'] == false) continue;
            final url = ((m['imageUrl'] ?? '') as String).trim();
            if (url.isEmpty) continue;
            final sub = ((m['subtitle'] ?? '') as String).trim();
            items.add(_BannerData(
              title: (m['title'] ?? '') as String,
              subtitle: '',
              imageUrl: url,
              link: sub.startsWith('http') ? sub : '',
            ));
          }
        }
        if (items.isEmpty) items = _defaultBanners.toList();
        _count = items.length;
        if (_page >= items.length) _page = 0;

        return Column(
          children: [
            SizedBox(
              height: 140,
              child: PageView.builder(
                controller: _ctrl,
                clipBehavior: Clip.none,
                itemCount: items.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => GestureDetector(
                  onTap: items[i].link.isEmpty
                      ? null
                      : () => _open(items[i].link),
                  child: _bannerCard(items[i]),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < items.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _page ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      color: i == _page
                          ? const Color(0xFFFFB82E)
                          : const Color(0x55FFFFFF),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _bannerCard(_BannerData b) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // بارڈر + گلو
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFFF3B8),
                  Color(0xFFB36BFF),
                  Color(0xFFFFB82E),
                  Color(0xFF9B4DFF),
                  Color(0xFFFFE27A),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFB36BFF).withOpacity(0.55),
                  blurRadius: 14,
                  spreadRadius: 1,
                ),
                BoxShadow(
                  color: const Color(0xFFFFB82E).withOpacity(0.25),
                  blurRadius: 22,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: SizedBox.expand(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: b.colors,
                    ),
                  ),
                  child: b.imageUrl.isNotEmpty
                      ? Image.network(
                          b.imageUrl,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          errorBuilder: (_, __, ___) => const SizedBox(),
                        )
                      : Stack(
                          children: [
                            Positioned(
                              right: -10,
                              bottom: -20,
                              child: Icon(b.icon,
                                  size: 150, color: const Color(0x33FFFFFF)),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    b.title,
                                    style: const TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFFFE27A),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    b.subtitle,
                                    style: const TextStyle(
                                        fontSize: 15, color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
          // کونوں کے ستارے
          const Positioned(
              top: -6,
              left: -4,
              child: Icon(Icons.auto_awesome,
                  size: 20, color: Color(0xFFFFE27A))),
          const Positioned(
              top: -6,
              right: -4,
              child: Icon(Icons.auto_awesome,
                  size: 20, color: Color(0xFFFFE27A))),
          const Positioned(
              bottom: -6,
              left: -4,
              child: Icon(Icons.star_rounded,
                  size: 18, color: Color(0xFFFFB82E))),
          const Positioned(
              bottom: -6,
              right: -4,
              child: Icon(Icons.star_rounded,
                  size: 18, color: Color(0xFFFFB82E))),
          // اوپر بیچ میں ہیرا
          const Positioned(
            top: -9,
            left: 0,
            right: 0,
            child: Center(
                child: Icon(Icons.diamond_rounded,
                    size: 20, color: Color(0xFFFFD23F))),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CP / FAMILY / RANK kaarad
// ---------------------------------------------------------------------------
class _QuickCards extends StatelessWidget {
  const _QuickCards();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Row(
        children: [
          _card(context, 'CP', Icons.favorite_rounded,
              const [Color(0xFFD81B60), Color(0xFF5A0A2A)]),
          const SizedBox(width: 10),
          _card(context, 'Family', Icons.groups_rounded,
              const [Color(0xFF8E44FF), Color(0xFF3B1480)]),
          const SizedBox(width: 10),
          _card(context, 'Rank', Icons.emoji_events_rounded,
              const [Color(0xFF2E5BFF), Color(0xFF0B1B4D)]),
        ],
      ),
    );
  }

  Widget _card(
      BuildContext context, String label, IconData icon, List<Color> colors) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          final Widget page = label == 'CP'
              ? const CpScreen()
              : label == 'Family'
                  ? const FamilyScreen()
                  : const RankScreen();
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => page),
          );
        },
        child: Container(
          height: 92,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
            border: Border.all(color: const Color(0x66FFD23F)),
          ),
          child: Stack(
            children: [
              Positioned(
                top: 8,
                right: 8,
                child: Icon(icon, size: 44, color: const Color(0xFFFFE27A)),
              ),
              Positioned(
                left: 10,
                bottom: 8,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFFFFB82E),
                  ),
                  child: const Icon(Icons.arrow_forward_ios,
                      size: 12, color: Color(0xFF3B1480)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ROOM KAARD
// ---------------------------------------------------------------------------
class _RoomCard extends StatelessWidget {
  final String title;
  final String country;
  final String imageUrl;
  final int listeners;
  final VoidCallback onTap;

  const _RoomCard({
    required this.title,
    required this.country,
    required this.imageUrl,
    required this.listeners,
    required this.onTap,
  });

  Widget _fallback(List<Color> g) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: g,
        ),
      ),
      child: const Center(
        child: Icon(Icons.mic_rounded, size: 56, color: Color(0x55FFFFFF)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = _cardGradients[title.hashCode.abs() % _cardGradients.length];
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            imageUrl.isEmpty
                ? _fallback(g)
                : Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _fallback(g),
                  ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0xCC000000)],
                  stops: [0.5, 1.0],
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0x66000000),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.local_fire_department_rounded,
                        size: 15, color: Color(0xFFFF8A3D)),
                    const SizedBox(width: 3),
                    Text(
                      '$listeners',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_flagOf(country)}  $country',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
