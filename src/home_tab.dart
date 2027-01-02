import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'coins_seller_screen.dart';
import 'cp_space_screen.dart' show openCpSpace;
import 'daily_checkin_dialog.dart';
import 'family_screen.dart' as new_family;
import 'leaderboard.dart';
import 'room.dart';
import 'room_info_sheet.dart';
import 'search_screen.dart';
import 'theme.dart';

const List<Map<String, String>> _kCountries = [
  {'name': 'ALL', 'flag': '🌍'},
  {'name': 'Pakistan', 'flag': '🇵🇰'},
  {'name': 'India', 'flag': '🇮🇳'},
  {'name': 'Bangladesh', 'flag': '🇧🇩'},
  {'name': 'Philippines', 'flag': '🇵🇭'},
  {'name': 'Malaysia', 'flag': '🇲🇾'},
  {'name': 'Myanmar', 'flag': '🇲🇲'},
];

String _flagOf(String country) {
  for (final c in _kCountries) {
    if (c['name'] == country) return c['flag']!;
  }
  return '🌍';
}

const List<List<Color>> _cardGradients = [
  [Color(0xFF177827), Color(0xFF146C23)],
  [Color(0xFF117C23), Color(0xFF0F671D)],
  [Color(0xFF00695C), Color(0xFF1A237E)],
  [Color(0xFF00DC25), Color(0xFF147124)],
];

// ---------------------------------------------------------------------------
// تصویر دکھانے کا مددگار: عام لنک (http) بھی چلتا ہے اور ایڈمن پینل سے
// اپلوڈ کی ہوئی تصویر (data:image/...;base64,...) بھی۔
// ---------------------------------------------------------------------------
final Map<String, MemoryImage> _picCache = {};

Widget _bannerPic(String url) {
  if (url.startsWith('data:image')) {
    try {
      final img = _picCache.putIfAbsent(
        url,
        () => MemoryImage(base64Decode(url.substring(url.indexOf(',') + 1))),
      );
      return Image(
        image: img,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const SizedBox(),
      );
    } catch (_) {
      return const SizedBox();
    }
  }
  return Image.network(
    url,
    fit: BoxFit.cover,
    width: double.infinity,
    height: double.infinity,
    errorBuilder: (_, __, ___) => const SizedBox(),
  );
}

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
  int _tab = 1; // 0 = Mine, 1 = Hot, 2 = Discover
  int _sub = 0; // 0 = Visited, 1 = Follow, 2 = Joined
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>? _mineFuture;

  void _selectTab(int tab) {
    setState(() {
      _tab = tab;
      if (tab == 0) _mineFuture = _loadMine();
    });
  }

  Widget _topTab(String label, int tab) {
    final on = _tab == tab;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _selectTab(tab),
      child: Padding(
        padding: const EdgeInsets.only(right: 24, top: 8, bottom: 8),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 200),
          style: TextStyle(
            fontSize: on ? 22 : 17,
            fontWeight: on ? FontWeight.w800 : FontWeight.w600,
            color: on ? kGold : Colors.white,
          ),
          child: Text(label),
        ),
      ),
    );
  }

  Widget _topButton(String asset, String label, VoidCallback onTap,
      {bool busy = false}) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Image.asset(asset,
                  width: 44, height: 44, filterQuality: FilterQuality.high),
              if (busy)
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                      strokeWidth: 3, color: Color(0xFF0F671D)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Mine ٹیب: Visited / Follow / Joined روم
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _loadMine() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return [];
    final db = FirebaseFirestore.instance;
    final user = db.collection('users').doc(uid);
    List<String> hosts;
    if (_sub == 0) {
      final data = (await user.get()).data() ?? {};
      final visited = (data['visited'] as Map?) ?? {};
      final entries = visited.entries.toList()
        ..sort((a, b) {
          int time(dynamic v) =>
              v is Timestamp ? v.millisecondsSinceEpoch : 0;
          return time(b.value).compareTo(time(a.value));
        });
      hosts = [for (final e in entries) '${e.key}'];
    } else if (_sub == 1) {
      final snap = await user.collection('favorite_rooms').get();
      hosts = [for (final d in snap.docs) d.id];
    } else {
      final snap = await db
          .collection('room_profiles')
          .where('joined', arrayContains: uid)
          .get();
      hosts = [for (final d in snap.docs) d.id];
    }
    hosts = hosts.take(50).toList();

    final byHost = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    for (var i = 0; i < hosts.length; i += 10) {
      final snap = await db
          .collection('rooms')
          .where('hostId', whereIn: hosts.skip(i).take(10).toList())
          .get();
      for (final d in snap.docs) {
        byHost['${d.data()['hostId']}'] = d;
      }
    }
    return [
      for (final h in hosts)
        if (byHost[h] != null) byHost[h]!
    ];
  }

  Widget _buildSubTabs() {
    const labels = ['Visited', 'Follow', 'Joined'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() {
                _sub = i;
                _mineFuture = _loadMine();
              }),
              child: Container(
                margin: const EdgeInsets.only(right: 28),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                        color: _sub == i ? kGold : Colors.transparent,
                        width: 3),
                  ),
                ),
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _sub == i ? kGold : Colors.white70,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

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
    // Daily check-in abhi band hai, wapas lane ke liye agli line se // hata dein
    // WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowCheckIn());
    _watchMyCountry();
    _pinnedSub = FirebaseFirestore.instance
        .collection('rooms')
        .where('pinCountry', isGreaterThan: '')
        .snapshots()
        .listen((snap) {
      if (mounted) setState(() => _pinned = snap.docs);
    }, onError: (_) {});
  }

  // یوزر کا اپنا ملک (پروفائل کا Region): اس کے روم لسٹ میں سب سے اوپر آتے ہیں
  String _myCountry = '';
  // ایڈمن پینل سے پن کیے گئے آفیشل روم
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _pinned = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _pinnedSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _myCountrySub;

  void _watchMyCountry() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    _myCountrySub = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .listen((snap) {
      final c = ((snap.data()?['country'] ?? '') as String).trim();
      if (mounted && c != _myCountry) setState(() => _myCountry = c);
    });
  }

  @override
  void dispose() {
    _myCountrySub?.cancel();
    _pinnedSub?.cancel();
    super.dispose();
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
          'country': _myCountry.isNotEmpty
              ? _myCountry
              : (_country == 'ALL' ? 'Pakistan' : _country),
          'imageUrl': '',
          'listeners': 0,
          'hostId': user.uid,
          'hostName': user.displayName ?? 'Host',
          'createdAt': FieldValue.serverTimestamp(),
        };
        await rooms.doc(roomId).set(roomData);
      }

      // روم کا ملک مالک کے Region کے مطابق رکھیں
      if (_myCountry.isNotEmpty && roomData['country'] != _myCountry) {
        roomData['country'] = _myCountry;
        await rooms.doc(roomId).update({'country': _myCountry});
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
      backgroundColor: const Color(0xFF062A0C),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [kRoyal, Color(0xFF0C5618), kDeep],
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
                    _topTab('Mine', 0),
                    _topTab('Hot', 1),
                    _topTab('Discover', 2),
                    const Spacer(),
                    _topButton(
                      'top_search.png',
                      'Search',
                      () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const SearchScreen())),
                    ),
                    const SizedBox(width: 10),
                    // apna room: na ho to banta hai, ho to khulta hai
                    _topButton('top_myroom.png', 'My room', _openMyRoom,
                        busy: _opening),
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
                        if (_tab == 0) ...[
                          SliverToBoxAdapter(child: _buildSubTabs()),
                          _buildMine(),
                        ] else if (_tab == 1) ...[
                          const SliverToBoxAdapter(child: _QuickCards()),
                          ..._buildRooms(snap),
                        ] else
                          _note('Discover - coming soon'),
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
    final myId = FirebaseAuth.instance.currentUser?.uid;
    var docs = snap.data!.docs.where((d) {
      // Owner کو نکلے 3 منٹ سے زیادہ ہو گئے ہوں تو روم لسٹ میں نہ دکھے
      // پن والا روم نیچے الگ سے سب سے اوپر جڑتا ہے
      if (_pinned.any((p) => p.id == d.id)) return false;
      final left = d.data()['hostLeftAt'];
      if (left is Timestamp &&
          d.data()['hostId'] != myId &&
          DateTime.now().difference(left.toDate()).inMinutes >= 3) {
        return false;
      }
      if (_country == 'ALL') return true;
      return (d.data()['country'] ?? '') == _country;
    }).toList();

    // اپنے ملک کے روم پہلے، باقی نیچے (ہر حصے میں ترتیب وہی رہتی ہے)
    if (_myCountry.isNotEmpty) {
      bool local(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
          d.data()['country'] == _myCountry;
      final sorted = [...docs.where(local), ...docs.where((d) => !local(d))];
      docs = sorted;
    }

    // آفیشل روم: کبھی نہیں چھپتے۔ دیکھنے والے کے ملک والا سب سے پہلے
    final top = _country == 'ALL' ? _myCountry : _country;
    docs = [
      ..._pinned.where((d) => d.data()['pinCountry'] == top),
      ...docs,
      // ALL میں باقی ملکوں کے آفیشل روم آخر میں
      if (_country == 'ALL')
        ..._pinned.where((d) => d.data()['pinCountry'] != top),
    ];

    if (docs.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(40),
            child: Center(
              child: Text(
                'No rooms yet. Tap the house icon to start yours.',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ),
        ),
      ];
    }

    return [_grid(docs)];
  }

  Widget _note(String text) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Center(
          child: Text(text, style: const TextStyle(color: Colors.white70)),
        ),
      ),
    );
  }

  Widget _buildMine() {
    return FutureBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
      future: _mineFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        if (snap.hasError) return _note('Error: ${snap.error}');
        final docs = snap.data ?? [];
        if (docs.isEmpty) return _note('No rooms yet');
        return _grid(docs);
      },
    );
  }

  Widget _grid(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    return SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.855,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, i) {
              final d = docs[i].data();
              final title = (d['title'] ?? '') as String;
              return _RoomCard(
                roomId: docs[i].id,
                hostId: (d['hostId'] ?? '') as String,
                title: title,
                country: (d['country'] ?? '') as String,
                imageUrl: (d['imageUrl'] ?? '') as String,
                pinCountry: (d['pinCountry'] ?? '').toString(),
                listeners: ((d['listeners'] ?? 0) as num).toInt(),
                onTap: () async {
                  await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RoomScreen(
                      roomId: docs[i].id,
                      title: title,
                      hostId: (d['hostId'] ?? '') as String,
                    ),
                  ),
                  );
                  // روم سے واپسی پر Mine کی فہرست تازہ
                  if (mounted && _tab == 0) {
                    setState(() => _mineFuture = _loadMine());
                  }
                },
              );
            },
            childCount: docs.length,
          ),
        ),
      );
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
    this.colors = const [Color(0xFF177827), Color(0xFF146C23)],
    this.icon = Icons.celebration,
  });
}

const List<_BannerData> _defaultBanners = [
  _BannerData(
    title: 'Welcome to RunaPlay',
    subtitle: 'Live voice rooms with friends',
    colors: [Color(0xFF177827), Color(0xFF146C23)],
    icon: Icons.headphones_rounded,
  ),
  _BannerData(
    title: 'Weekly Star',
    subtitle: 'Send gifts and climb the rank',
    colors: [Color(0xFF00DC25), Color(0xFF147124)],
    icon: Icons.star_rounded,
  ),
  _BannerData(
    title: 'Invite Friends',
    subtitle: 'Create a room and talk together',
    colors: [Color(0xFF00897B), Color(0xFF1A237E)],
    icon: Icons.group_add_rounded,
  ),
];

// بینر کی تصویر کا خانہ 720 : 258 کے تناسب پر رہتا ہے (نئے فریم کے اندر کا سائز)۔
// فریم (banner_frame.png) کی اصل پیمائش: چوڑائی، اونچائی، بارڈر، اندرونی گولائی
const double _fW = 2001, _fH = 745, _fIn = 24, _fRad = 80;

class _BannerSlider extends StatefulWidget {
  const _BannerSlider();

  @override
  State<_BannerSlider> createState() => _BannerSliderState();
}

class _BannerSliderState extends State<_BannerSlider> {
  // فریم کے اندر والے خانے میں ایک وقت میں ایک ہی بینر دکھتا ہے
  final PageController _ctrl = PageController();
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
    // ایڈمن پینل میں بینر کے link میں coins_seller لکھا ہو تو ایپ کی اپنی اسکرین کھلے
    if (link.trim() == 'coins_seller') {
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => const CoinsSellerScreen()));
      return;
    }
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
      // imageUrl عام لنک بھی ہو سکتا ہے اور پینل سے اپلوڈ کی ہوئی تصویر بھی (data:image...)
      // 'link' فیلڈ میں http لنک ہو تو بینر پر ٹیپ سے وہ کھلے گا۔
      // (پرانے بینرز کے لیے subtitle میں http لنک بھی چلتا رہے گا۔)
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
            final lnk = ((m['link'] ?? '') as String).trim();
            items.add(_BannerData(
              title: (m['title'] ?? '') as String,
              subtitle: '',
              imageUrl: url,
              link: (lnk.startsWith('http') || lnk == 'coins_seller')
                  ? lnk
                  : (sub.startsWith('http') ? sub : ''),
            ));
          }
        }
        if (items.isEmpty) items = _defaultBanners.toList();
        _count = items.length;
        if (_page >= items.length) _page = 0;

        // فریم کی چوڑائی اور اونچائی (فریم اپنی جگہ ٹھہرا رہتا ہے)
        final screenW = MediaQuery.of(context).size.width;
        final frameW = screenW - 20;
        final frameH = frameW * _fH / _fW;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: SizedBox(
                width: frameW,
                height: frameH,
                child: Stack(
                  children: [
                    // اندر والا خانہ: صرف بینر سلائیڈ ہوتے ہیں
                    Positioned(
                      left: frameW * _fIn / _fW,
                      top: frameW * _fIn / _fW,
                      right: frameW * _fIn / _fW,
                      bottom: frameW * _fIn / _fW,
                      child: ClipRRect(
                        borderRadius:
                            BorderRadius.circular(frameW * _fRad / _fW),
                        child: PageView.builder(
                          controller: _ctrl,
                          itemCount: items.length,
                          onPageChanged: (i) => setState(() => _page = i),
                          itemBuilder: (context, i) => GestureDetector(
                            onTap: items[i].link.isEmpty
                                ? null
                                : () => _open(items[i].link),
                            child: _bannerContent(items[i]),
                          ),
                        ),
                      ),
                    ),
                    // فریم سب کے اوپر، ایک ہی جگہ پر ساکن
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Image.asset(
                          'banner_frame.png',
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                    // ڈاٹس بینر کے اندر نیچے
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: frameW * _fIn / _fW + 6,
                      child: IgnorePointer(
                        child: Row(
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
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
          ],
        );
      },
    );
  }

  // ایک بینر کا اندرونی مواد (فریم کے بغیر)
  Widget _bannerContent(_BannerData b) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: b.colors,
        ),
      ),
      child: b.imageUrl.isNotEmpty
          ? _bannerPic(b.imageUrl)
          : Stack(
              children: [
                Positioned(
                  right: -10,
                  bottom: -16,
                  child: Icon(b.icon,
                      size: 110, color: const Color(0x33FFFFFF)),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFFFE27A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        b.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// CP / FAMILY / RANK kaarad (تصویر والے)
// ---------------------------------------------------------------------------
class _QuickCards extends StatelessWidget {
  const _QuickCards();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Row(
        children: [
          _card(context, 'Family', 'family.png'),
          const SizedBox(width: 6),
          _card(context, 'Rank', 'rank.png'),
          const SizedBox(width: 6),
          _card(context, 'CP', 'cp.png'),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, String label, String asset) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          // CP: وہی صحیح "cp space" صفحہ جو My Tool والا CP کھولتا ہے
          if (label == 'CP') {
            openCpSpace(context);
            return;
          }
          // Family: نئی فیملی اسکرین (family_screen.dart)
          final Widget page = label == 'Family'
              ? const new_family.FamilyScreen()
              : const LeaderboardScreen();
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => page),
          );
        },
        // تصویر میں سنہری فریم پہلے سے موجود ہے، اس لیے الگ بارڈر نہیں
        child: AspectRatio(
          aspectRatio: 1.47,
          child: Image.asset(
            asset,
            fit: BoxFit.fill,
            filterQuality: FilterQuality.high,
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
  final String roomId;
  final String hostId;
  final String title;
  final String country;
  final String imageUrl;
  final int listeners;
  final VoidCallback onTap;
  final String pinCountry; // خالی نہ ہو تو آفیشل روم

  const _RoomCard({
    required this.roomId,
    required this.hostId,
    required this.title,
    required this.country,
    required this.imageUrl,
    required this.listeners,
    required this.onTap,
    this.pinCountry = '',
  });

  // آفیشل روم کا بارڈر: اوپر ملک کا نام، نیچے Official Room
  Widget _official(Widget card) {
    if (pinCountry.isEmpty) return card;
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth, h = c.maxHeight;
      Widget label(String text, double left, double top, double width) =>
          Positioned(
            left: w * left,
            top: h * top,
            width: w * width,
            height: h * 0.09,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(text,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800)),
            ),
          );
      return Stack(children: [
        Positioned(
            left: w * 0.06,
            right: w * 0.06,
            top: h * 0.12,
            bottom: h * 0.17,
            child: card),
        Positioned.fill(
            child: IgnorePointer(
                child: Image.asset('official_border.png', fit: BoxFit.fill))),
        label(pinCountry, 0.28, 0.062, 0.44),
        label('Official Room', 0.19, 0.855, 0.62),
      ]);
    });
  }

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
    return GestureDetector(
      onTap: onTap,
      child: _official(hostId.isEmpty
          ? _card(const <String, dynamic>{})
          : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: roomProfile(hostId).snapshots(),
              builder: (context, snap) =>
                  _card(snap.data?.data() ?? const <String, dynamic>{}),
            )),
    );
  }

  // room_profiles mein jitne log join / admin hain (owner ke ilawa)
  int _joinedCount(Map<String, dynamic> p) => <String>{
        for (final key in const ['admins', 'joined'])
          for (final id in (p[key] as List?) ?? const []) '$id',
      }.difference({hostId}).length;

  // Cream card, sunehri baarr: tasveer, ginti, naam + jhanda, bio
  Widget _card(Map<String, dynamic> profile) {
    const cream = Color(0xFFFFF6EA);
    final g = _cardGradients[title.hashCode.abs() % _cardGradients.length];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: cream,
        borderRadius: BorderRadius.circular(16),
      ),
      // baarr sab ke upar, taake tasveer usay na dhaanpe
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE3C65A), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _fallback(g),
                if (imageUrl.isNotEmpty) _bannerPic(imageUrl),
                // tasveer neeche se cream mein ghul jati hai
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 34,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00FFF6EA), cream],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 7,
                  right: 7,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0x99442A1A),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.bar_chart_rounded,
                            size: 14, color: Colors.white),
                        const SizedBox(width: 3),
                        Text(
                          '${_joinedCount(profile)}',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF7A4A14),
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(_flagOf(country),
                        style: const TextStyle(fontSize: 14)),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  announcementOf(profile),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(color: Color(0xFF4E342E), fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CP / FAMILY / RANK اسکرینیں (پہلے quick_screens.dart میں تھیں)
// ---------------------------------------------------------------------------
// رینک 'users' کلیکشن کے اس فیلڈ کے حساب سے بنے گا۔
// اپنی ایپ میں جو فیلڈ استعمال ہوتا ہے (مثلاً coins, totalGifts) وہ یہاں لکھ دیں۔
const String kRankField = 'coins';

const Color _gold = Color(0xFFFFB82E);
const Color _goldLight = Color(0xFFFFE27A);
const Color _deepPurple = Color(0xFF0F5E1C);

String _s(dynamic v) => (v ?? '').toString().trim();

String _userName(Map<String, dynamic> m) {
  final n = _s(m['name']).isNotEmpty ? _s(m['name']) : _s(m['displayName']);
  return n.isEmpty ? 'User' : n;
}

String _userPhoto(Map<String, dynamic> m) =>
    _s(m['photoUrl']).isNotEmpty ? _s(m['photoUrl']) : _s(m['photoURL']);

// ---------------------------------------------------------------------------
// مشترکہ ڈھانچہ
// ---------------------------------------------------------------------------
class _Page extends StatelessWidget {
  final String title;
  final Widget body;
  final Widget? fab;

  const _Page({required this.title, required this.body, this.fab});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF062A0C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF137123),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: _goldLight,
          ),
        ),
      ),
      floatingActionButton: fab,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [kRoyal, Color(0xFF0C5618), kDeep],
          ),
        ),
        child: body,
      ),
    );
  }
}

Widget _list(
  AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snap,
  String emptyText,
  Widget Function(QueryDocumentSnapshot<Map<String, dynamic>> d, int i) item,
) {
  if (snap.hasError) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text('Error: ${snap.error}',
            style: const TextStyle(color: Colors.white70)),
      ),
    );
  }
  if (!snap.hasData) {
    return const Center(child: CircularProgressIndicator());
  }
  final docs = snap.data!.docs;
  if (docs.isEmpty) {
    return Center(
      child: Text(emptyText, style: const TextStyle(color: Colors.white70)),
    );
  }
  return ListView.separated(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
    itemCount: docs.length,
    separatorBuilder: (_, __) => const SizedBox(height: 10),
    itemBuilder: (context, i) => item(docs[i], i),
  );
}

BoxDecoration _cardBox(List<Color> colors) => BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
      border: Border.all(color: const Color(0x66FFD23F)),
    );

class _Avatar extends StatelessWidget {
  final String url;
  final String name;
  final double radius;

  const _Avatar({required this.url, required this.name, this.radius = 24});

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0x44FFFFFF),
      backgroundImage: url.isEmpty ? null : NetworkImage(url),
      child: url.isEmpty
          ? Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            )
          : null,
    );
  }
}

// ---------------------------------------------------------------------------
// FAMILY (پرانی اسکرین)
// ہوم کا Family ٹائل اب family_screen.dart والی نئی اسکرین کھولتا ہے۔
// یہ پرانی کلاس صرف اس لیے رکھی ہے کہ کسی اور فائل میں حوالہ ہو تو بلڈ نہ ٹوٹے۔
// ---------------------------------------------------------------------------
class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  Future<void> _createFamily(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final col = FirebaseFirestore.instance.collection('families');
    final messenger = ScaffoldMessenger.of(context);

    try {
      final mine = await col.where('ownerId', isEqualTo: user.uid).limit(1).get();
      if (mine.docs.isNotEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('You already have a family')),
        );
        return;
      }
      if (!context.mounted) return;

      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Create Family'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Family name'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Create'),
            ),
          ],
        ),
      );
      final name = ctrl.text.trim();
      if (ok != true || name.isEmpty) return;

      await col.doc(user.uid).set({
        'name': name,
        'ownerId': user.uid,
        'ownerName': user.displayName ?? 'Owner',
        'members': 1,
        'memberIds': [user.uid],
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _join(BuildContext context, String familyId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await FirebaseFirestore.instance
          .collection('families')
          .doc(familyId)
          .update({
        'memberIds': FieldValue.arrayUnion([user.uid]),
        'members': FieldValue.increment(1),
      });
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return _Page(
      title: 'Family',
      fab: FloatingActionButton.extended(
        backgroundColor: _gold,
        foregroundColor: _deepPurple,
        onPressed: () => _createFamily(context),
        icon: const Icon(Icons.add),
        label: const Text('Create Family'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('families')
            .orderBy('createdAt', descending: true)
            .limit(50)
            .snapshots(),
        builder: (context, snap) => _list(
          snap,
          'No family yet. Create the first one!',
          (d, i) {
            final m = d.data();
            final members = (m['members'] as num?)?.toInt() ?? 1;
            final ids = List<String>.from((m['memberIds'] as List?) ?? const []);
            final joined = ids.contains(uid);
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: _cardBox(
                  const [Color(0xFF1DD13B), Color(0xFF0F5E1C)]),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 26,
                    backgroundColor: Color(0x33FFFFFF),
                    child: Icon(Icons.groups_rounded,
                        color: _goldLight, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _s(m['name']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Owner: ${_s(m['ownerName'])}  •  $members members',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  joined
                      ? const Icon(Icons.check_circle_rounded,
                          color: _goldLight)
                      : FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _gold,
                            foregroundColor: _deepPurple,
                          ),
                          onPressed: () => _join(context, d.id),
                          child: const Text('Join'),
                        ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// RANK
// ---------------------------------------------------------------------------
class RankScreen extends StatelessWidget {
  const RankScreen({super.key});

  static const List<Color> _medal = [
    Color(0xFFFFD23F),
    Color(0xFFCFD8DC),
    Color(0xFFCD7F32),
  ];

  @override
  Widget build(BuildContext context) {
    return _Page(
      title: 'Rank',
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .orderBy(kRankField, descending: true)
            .limit(50)
            .snapshots(),
        builder: (context, snap) => _list(
          snap,
          'No ranking yet.',
          (d, i) {
            final m = d.data();
            final name = _userName(m);
            final value = (m[kRankField] as num?)?.toInt() ?? 0;
            final top = i < 3;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: _cardBox(top
                  ? const [Color(0xFF1F9934), Color(0xFF0E5E1B)]
                  : const [Color(0xFF135E20), Color(0xFF0A4414)]),
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    child: top
                        ? Icon(Icons.emoji_events_rounded,
                            color: _medal[i], size: 30)
                        : Text(
                            '${i + 1}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: EdgeInsets.all(top ? 3 : 0),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: top ? _medal[i] : null,
                      boxShadow: top
                          ? [BoxShadow(color: _medal[i], blurRadius: 12)]
                          : null,
                    ),
                    child: _Avatar(
                        url: _userPhoto(m), name: name, radius: top ? 32 : 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const Icon(Icons.monetization_on_rounded,
                      color: _goldLight, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    '$value',
                    style: const TextStyle(
                      color: _goldLight,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CP (پرانی خالی فہرست)
// اب Home کا CP ٹائل یہ صفحہ نہیں کھولتا، وہ openCpSpace(context) کھولتا ہے۔
// یہ کلاس صرف اس لیے رکھی ہے کہ کسی اور فائل میں اس کا حوالہ ہو تو بلڈ نہ ٹوٹے۔
// اگر کہیں استعمال نہیں ہو رہی تو پورا یہ حصہ ڈیلیٹ کیا جا سکتا ہے۔
// ---------------------------------------------------------------------------
class CpScreen extends StatelessWidget {
  const CpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _Page(
      title: 'CP',
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('cp')
            .orderBy('createdAt', descending: true)
            .limit(50)
            .snapshots(),
        builder: (context, snap) => _list(
          snap,
          'No CP yet.',
          (d, i) {
            final m = d.data();
            final n1 = _s(m['user1Name']);
            final n2 = _s(m['user2Name']);
            return Container(
              padding: const EdgeInsets.all(14),
              decoration:
                  _cardBox(const [Color(0xFFD81B60), Color(0xFF5A0A2A)]),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _Avatar(
                            url: _s(m['user1Photo']),
                            name: n1,
                            radius: 28),
                        const SizedBox(height: 6),
                        Text(
                          n1.isEmpty ? 'User' : n1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.favorite_rounded,
                      color: _goldLight, size: 34),
                  Expanded(
                    child: Column(
                      children: [
                        _Avatar(
                            url: _s(m['user2Photo']),
                            name: n2,
                            radius: 28),
                        const SizedBox(height: 6),
                        Text(
                          n2.isEmpty ? 'User' : n2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
