import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'room.dart';

const Map<String, String> kRegionFlags = {
  'Pakistan': '🇵🇰',
  'India': '🇮🇳',
  'Bangladesh': '🇧🇩',
  'Philippines': '🇵🇭',
  'Myanmar': '🇲🇲',
  'Arab': '🇸🇦',
};

Color hexColor(String? hex, Color fallback) {
  if (hex == null || hex.isEmpty) return fallback;
  final h = hex.replaceAll('#', '');
  final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return v == null ? fallback : Color(v);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _tab,
          children: const [
            HomeTab(),
            Center(child: Text('Moments - coming soon')),
            Center(child: Text('Chat - coming soon')),
            ProfileTab(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.photo_library), label: 'Moment'),
          NavigationDestination(icon: Icon(Icons.chat_bubble), label: 'Chat'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Me'),
        ],
      ),
    );
  }
}

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final _me = FirebaseAuth.instance.currentUser!;
  final _rooms = FirebaseFirestore.instance
      .collection('rooms')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots();
  String _region = 'ALL';
  bool _mine = false;

  void _soon(String n) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$n is coming soon')));
  }

  void _showRank() {
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .orderBy('diamonds', descending: true)
              .limit(20)
              .snapshots(),
          builder: (c, s) {
            final docs = s.data?.docs ??
                <QueryDocumentSnapshot<Map<String, dynamic>>>[];
            return ListView.builder(
              itemCount: docs.length,
              itemBuilder: (c, i) {
                final d = docs[i].data();
                return ListTile(
                  leading: Text('${i + 1}'),
                  title: Text('${d['name'] ?? ''}'),
                  trailing: Text('💎 ${d['diamonds'] ?? 0}'),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _create() async {
    final ctrl = TextEditingController();
    String region = 'Pakistan';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => AlertDialog(
          title: const Text('New room'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Room name'),
              ),
              const SizedBox(height: 12),
              DropdownButton<String>(
                value: region,
                isExpanded: true,
                items: [
                  for (final r in kRegionFlags.keys)
                    DropdownMenuItem(
                        value: r, child: Text('${kRegionFlags[r]} $r')),
                ],
                onChanged: (v) => setS(() => region = v ?? region),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Create')),
          ],
        ),
      ),
    );
    final title = ctrl.text.trim();
    if (ok != true || title.isEmpty) return;
    final ref = await FirebaseFirestore.instance.collection('rooms').add({
      'title': title,
      'region': region,
      'hostId': _me.uid,
      'hostName': _me.displayName ?? 'Host',
      'createdAt': FieldValue.serverTimestamp(),
    });
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            RoomScreen(roomId: ref.id, title: title, hostId: _me.uid),
      ),
    );
  }

  Widget _tabText(String t, bool on, VoidCallback f) {
    return GestureDetector(
      onTap: f,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          t,
          style: TextStyle(
            fontSize: on ? 22 : 17,
            fontWeight: on ? FontWeight.bold : FontWeight.normal,
            color: on ? Colors.white : Colors.white70,
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final regions = ['ALL', ...kRegionFlags.keys];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: Row(
            children: [
              _tabText('Mine', _mine, () => setState(() => _mine = true)),
              _tabText('Hot', !_mine, () => setState(() => _mine = false)),
              const Spacer(),
              IconButton(
                  onPressed: _create,
                  icon: const Icon(Icons.add_circle_outline)),
            ],
          ),
        ),
        const BannerCarousel(),
        SizedBox(
          height: 56,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: regions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (c, i) {
              final r = regions[i];
              return Center(
                child: ChoiceChip(
                  label: Text(i == 0 ? 'ALL' : '${kRegionFlags[r]} $r'),
                  selected: _region == r,
                  onSelected: (_) => setState(() => _region = r),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              _Tile('CP', Icons.favorite,
                  const [Color(0xFFB0123A), Color(0xFF5A0A2A)],
                  () => _soon('CP')),
              const SizedBox(width: 10),
              _Tile('Family', Icons.groups,
                  const [Color(0xFF7B2FF7), Color(0xFF3A1670)],
                  () => _soon('Family')),
              const SizedBox(width: 10),
              _Tile('Rank', Icons.emoji_events,
                  const [Color(0xFFC98A00), Color(0xFF4A3300)], _showRank),
            ],
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _card(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    final title = '${d['title'] ?? ''}';
    final region = '${d['region'] ?? 'Pakistan'}';
    final hue = (doc.id.hashCode.abs() % 360).toDouble();
    final c1 = HSVColor.fromAHSV(1, hue, 0.6, 0.55).toColor();
    final c2 = HSVColor.fromAHSV(1, (hue + 50) % 360, 0.7, 0.3).toColor();
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RoomScreen(
              roomId: doc.id, title: title, hostId: '${d['hostId'] ?? ''}'),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [c1, c2],
                ),
                border: Border.all(color: Colors.amber, width: 1.5),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Text(
                      title.isEmpty
                          ? '🎙️'
                          : String.fromCharCode(title.runes.first)
                              .toUpperCase(),
                      style: const TextStyle(
                          fontSize: 54, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 8,
                    child: Text(
                      'Host: ${d['hostName'] ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${kRegionFlags[region] ?? '🌐'} $title',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3A1670), Color(0xFF15101F)],
        ),
      ),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _header()),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _rooms,
            builder: (context, snap) {
              if (snap.hasError) {
                return SliverToBoxAdapter(
                    child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text('Error: ${snap.error}')));
              }
              if (!snap.hasData) {
                return const SliverToBoxAdapter(
                    child: Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(child: CircularProgressIndicator())));
              }
              final docs = snap.data!.docs.where((d) {
                final m = d.data();
                if (_mine && m['hostId'] != _me.uid) return false;
                if (_region != 'ALL' && m['region'] != _region) return false;
                return true;
              }).toList();
              if (docs.isEmpty) {
                return const SliverToBoxAdapter(
                    child: Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(
                            child: Text('No rooms here yet. Tap + to create.'))));
              }
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (c, i) => _card(docs[i]),
                    childCount: docs.length,
                  ),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.9,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final String label;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;
  const _Tile(this.label, this.icon, this.colors, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 70,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(colors: colors),
            border: Border.all(color: Colors.amber.withOpacity(0.7)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.amber),
              Text(label,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }
}

class BannerCarousel extends StatefulWidget {
  const BannerCarousel({super.key});

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  final _controller = PageController(viewportFraction: 0.94);
  final _stream = FirebaseFirestore.instance.collection('banners').snapshots();
  Timer? _timer;
  int _page = 0;
  int _count = 0;

  static const List<Map<String, dynamic>> _defaults = [
    {
      'title': 'Weekly CP',
      'subtitle': 'Find your partner in voice rooms',
      'color1': '#7B2FF7',
      'color2': '#F107A3',
    },
    {
      'title': 'Send Gifts',
      'subtitle': 'Earn diamonds from every gift',
      'color1': '#F7971E',
      'color2': '#FF512F',
    },
    {
      'title': 'Welcome to Runaplay',
      'subtitle': 'Create a room and invite friends',
      'color1': '#1FA2FF',
      'color2': '#12D8FA',
    },
  ];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_count < 2 || !_controller.hasClients) return;
      _controller.animateToPage(
        (_page + 1) % _count,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Widget _gradient(Map<String, dynamic> m) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          hexColor('${m['color1'] ?? ''}', const Color(0xFF7B2FF7)),
          hexColor('${m['color2'] ?? ''}', const Color(0xFFF107A3)),
        ]),
      ),
      padding: const EdgeInsets.all(18),
      alignment: Alignment.centerLeft,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${m['title'] ?? ''}',
              style:
                  const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text('${m['subtitle'] ?? ''}'),
        ],
      ),
    );
  }

  Widget _item(Map<String, dynamic> m) {
    final img = '${m['imageUrl'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: img.isEmpty
            ? _gradient(m)
            : Image.network(img,
                fit: BoxFit.cover,
                width: double.infinity,
                errorBuilder: (c, e, s) => _gradient(m)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        final docs =
            snap.data?.docs ?? <QueryDocumentSnapshot<Map<String, dynamic>>>[];
        final items = <Map<String, dynamic>>[];
        for (final d in docs) {
          final m = d.data();
          if (m['active'] == false) continue;
          items.add(m);
        }
        items.sort((a, b) => ((a['order'] ?? 0) as num)
            .compareTo((b['order'] ?? 0) as num));
        final list = items.isEmpty ? _defaults : items;
        _count = list.length;
        return Column(
          children: [
            SizedBox(
              height: 150,
              child: PageView.builder(
                controller: _controller,
                itemCount: list.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (c, i) => _item(list[i]),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (int i = 0; i < list.length; i++)
                  Container(
                    width: i == _page ? 18 : 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i == _page ? Colors.amber : Colors.white38,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref.snapshots(),
      builder: (context, snap) {
        final d = snap.data?.data() ?? {};
        final coins = (d['coins'] ?? 0) as num;
        final diamonds = (d['diamonds'] ?? 0) as num;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: CircleAvatar(
                radius: 44,
                backgroundImage: (user.photoURL ?? '').isNotEmpty
                    ? NetworkImage(user.photoURL!)
                    : null,
                child: (user.photoURL ?? '').isEmpty
                    ? const Icon(Icons.person, size: 44)
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(user.displayName ?? '',
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
            ),
            Center(child: Text(user.email ?? '')),
            const SizedBox(height: 24),
            Card(
              child: ListTile(
                leading: const Text('🪙', style: TextStyle(fontSize: 28)),
                title: Text('Coins: ${coins.toInt()}'),
                subtitle: const Text('Used to send gifts'),
                trailing: TextButton(
                  onPressed: () => ref.set(
                      {'coins': FieldValue.increment(500)},
                      SetOptions(merge: true)),
                  child: const Text('+500 test'),
                ),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Text('💎', style: TextStyle(fontSize: 28)),
                title: Text('Diamonds: ${diamonds.toInt()}'),
                subtitle: const Text('Earned from gifts you receive'),
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () async {
                await GoogleSignIn().signOut();
                await FirebaseAuth.instance.signOut();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ],
        );
      },
    );
  }
}
