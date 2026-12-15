// royal_me_screen.dart
// Maroon + Gold theme. Har user ka apna data (UserProfile) pass hota hai,
// isliye jo bhi login kare use apna naam, ID, photo, followers dikhenge.

import 'package:flutter/material.dart';

// ---------- 1) THEME (poori app ke liye) ----------
class Royal {
  static const bg = Color(0xFF1C0004);
  static const bg2 = Color(0xFF3A0008);
  static const gold = Color(0xFFF6D27A);
  static const gold2 = Color(0xFFC8932F);
  static const gold3 = Color(0xFFFFF1B8);

  static const goldGradient = LinearGradient(
      colors: [gold2, gold3, gold, gold2],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight);

  static const bgGradient = RadialGradient(
      center: Alignment(0, -1), radius: 1.4, colors: [Color(0xFF5A0010), bg2, bg]);

  static ThemeData theme() => ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        fontFamily: 'Roboto',
        colorScheme: const ColorScheme.dark(primary: gold, surface: bg),
      );
}

// Gold chamakdar text/icon
class GoldShine extends StatelessWidget {
  final Widget child;
  const GoldShine({super.key, required this.child});
  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => Royal.goldGradient.createShader(r),
        blendMode: BlendMode.srcIn,
        child: child,
      );
}

// Gold border wali frame
class GoldFrame extends StatelessWidget {
  final Widget child;
  final double radius;
  const GoldFrame({super.key, required this.child, this.radius = 26});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: Royal.goldGradient,
          boxShadow: [BoxShadow(color: Royal.gold.withOpacity(.25), blurRadius: 22)],
        ),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius - 2),
            gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF42000B), Color(0xFF1D0004)]),
          ),
          child: child,
        ),
      );
}

// ---------- 2) USER MODEL (apne backend/API se fill karein) ----------
class UserProfile {
  final String name, id, avatarUrl;
  final int visitors, following, followers;
  const UserProfile({
    required this.name,
    required this.id,
    required this.avatarUrl,
    this.visitors = 0,
    this.following = 0,
    this.followers = 0,
  });
}

// ---------- 3) ME SCREEN ----------
class MeScreen extends StatelessWidget {
  final UserProfile user; // login user ka data yahan aata hai
  const MeScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final items = <_Item>[
      _Item('Family', Icons.groups),
      _Item('CP', Icons.favorite),
      _Item('Brother and Sister', Icons.diversity_3),
      _Item('Host Center', Icons.emoji_events),
      _Item('BD Center', Icons.handshake),
      _Item('Level', Icons.military_tech),
      _Item('Contact Official', Icons.headset_mic),
      _Item('Contact Manager', Icons.phone_in_talk),
      _Item('Become a Manager', Icons.verified_user),
      _Item('Setting', Icons.settings),
    ];
    return Container(
      decoration: const BoxDecoration(gradient: Royal.bgGradient),
      child: Stack(children: [
        // Arabian night city ki tasveer: assets/bg/arabian_night.png
        Positioned(
          top: 0, left: 0, right: 0,
          child: Opacity(
            opacity: .55,
            child: Image.asset('assets/bg/arabian_night.png',
                height: 380, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox(height: 380)),
          ),
        ),
        SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          children: [
            GoldFrame(child: _header()),
            const SizedBox(height: 16),
            GoldFrame(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: const [
                  _Vip(Icons.stars, 'VIP'),
                  _Vip(Icons.workspace_premium, 'SVIP'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.fromLTRB(0, 14, 0, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(50),
                gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF3A0008), Color(0xFF8A1020)]),
                border: const Border(bottom: BorderSide(color: Royal.gold2, width: 2)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: const [
                  _Quick(Icons.account_balance_wallet, 'Wallet'),
                  _Quick(Icons.shopping_bag, 'Bag'),
                  _Quick(Icons.storefront, 'Store'),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (final i in items) _Row(i),
          ],
        ),
        ),
      ]),
    );
  }

  Widget _header() => Column(children: [
        Container(
          width: 100,
          height: 100,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: Royal.goldGradient,
            boxShadow: [BoxShadow(color: Royal.gold.withOpacity(.6), blurRadius: 18)],
          ),
          child: CircleAvatar(backgroundImage: NetworkImage(user.avatarUrl)),
        ),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          GoldShine(
              child: Text(user.name,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700))),
          const SizedBox(width: 4),
          const Icon(Icons.male, color: Color(0xFF2E9BFF), size: 24), // female ke liye Icons.female + pink
          const SizedBox(width: 10),
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF5A0010),
              border: Border.all(color: Royal.gold2, width: 2),
            ),
            child: const Icon(Icons.edit_outlined, color: Royal.gold, size: 20),
          ),
        ]),
        Text('ID:${user.id}',
            style: const TextStyle(color: Color(0xFFB79A78), fontSize: 15)),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _stat(user.visitors, 'Visitors'),
          _stat(user.following, 'Following'),
          _stat(user.followers, 'Followers'),
        ]),
      ]);

  Widget _stat(int n, String l) => Column(children: [
        GoldShine(
            child: Text('$n',
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600))),
        Text(l, style: const TextStyle(fontSize: 16, color: Color(0xFFE8CF95))),
      ]);
}

class _Item {
  final String title;
  final IconData icon;
  _Item(this.title, this.icon);
}

class _Vip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Vip(this.icon, this.label);
  @override
  Widget build(BuildContext context) => Row(children: [
        GoldShine(child: Icon(icon, size: 42)),
        const SizedBox(width: 10),
        GoldShine(
            child: Text(label,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700))),
      ]);
}

class _Quick extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Quick(this.icon, this.label);
  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          width: 66,
          height: 66,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
                center: Alignment(-.3, -.4),
                colors: [Color(0xFFD02438), Color(0xFF5A0010)]),
            border: Border.all(color: Royal.gold, width: 3),
            boxShadow: [BoxShadow(color: Royal.gold.withOpacity(.45), blurRadius: 14)],
          ),
          child: Icon(icon, color: Royal.gold3, size: 30),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 17)),
      ]);
}

class _Row extends StatelessWidget {
  final _Item item;
  const _Row(this.item);
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () {}, // yahan apni screen open karein
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0x55C8932F))),
          ),
          child: Row(children: [
            GoldShine(child: Icon(item.icon, size: 36)),
            const SizedBox(width: 18),
            Expanded(
                child: GoldShine(
                    child: Text(item.title, style: const TextStyle(fontSize: 21)))),
            const Icon(Icons.chevron_right, color: Colors.white, size: 30),
          ]),
        ),
      );
}

// ---------- 4) POORI APP KA SHELL (bottom nav, har user ke liye same) ----------
void main() => runApp(MaterialApp(
      theme: Royal.theme(),
      debugShowCheckedModeBanner: false,
      home: const Shell(),
    ));

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 3;
  // currentUser ko apne login/API se replace karein
  final currentUser = const UserProfile(
      name: 'Faris', id: '81', avatarUrl: 'https://i.pravatar.cc/200',
      visitors: 511, following: 0, followers: 224);

  @override
  Widget build(BuildContext context) {
    final pages = [
      const Center(child: Text('Room')),
      const Center(child: Text('Moment')),
      const Center(child: Text('Message')),
      MeScreen(user: currentUser),
    ];
    return Scaffold(
      body: pages[tab],
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Royal.gold2, width: 2)),
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: BottomNavigationBar(
          currentIndex: tab,
          onTap: (i) => setState(() => tab = i),
          backgroundColor: const Color(0xFF1D0004),
          type: BottomNavigationBarType.fixed,
          selectedItemColor: Royal.gold,
          unselectedItemColor: const Color(0xFFC9B08A),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.workspace_premium), label: 'Room'),
            BottomNavigationBarItem(icon: Icon(Icons.explore_outlined), label: 'Moment'),
            BottomNavigationBarItem(
                icon: Badge(label: Text('1'), child: Icon(Icons.chat_bubble_outline)),
                label: 'Message'),
            BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Me'),
          ],
        ),
      ),
    );
  }
}
