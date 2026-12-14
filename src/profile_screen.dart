import 'package:flutter/material.dart';

/// Profile screen: header, stats, VIP cards, quick actions and "My Tool" grid.
/// Replace the placeholder icons with your own assets (Image.asset).
class ProfileScreen extends StatelessWidget {
  final String name;
  final String userId;
  final int following;
  final int visitors;
  final int followers;
  final int coins;
  final int diamonds;

  const ProfileScreen({
    super.key,
    required this.name,
    required this.userId,
    this.following = 0,
    this.visitors = 0,
    this.followers = 0,
    this.coins = 0,
    this.diamonds = 0,
  });

  void _open(BuildContext context, String title, {Widget? page}) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => page ?? PlaceholderPage(title: title),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F1FA),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _header(context),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(
                child: _vipCard('VIP', 'VIP Center',
                    const [Color(0xFF3A1C8F), Color(0xFF7B4DFF)],
                    () => _open(context, 'VIP Center')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _vipCard('SVIP', 'SVIP Center',
                    const [Color(0xFF8B1A1A), Color(0xFFE53935)],
                    () => _open(context, 'SVIP Center')),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          _card(Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _tile(Icons.account_balance_wallet, 'Wallet',
                  () => _open(context, 'Wallet',
                      page: WalletPage(coins: coins, diamonds: diamonds))),
              _tile(Icons.storefront, 'Store', () => _open(context, 'Store')),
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
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.9,
                children: [
                  for (final t in _tools)
                    _gridItem(t.$1, t.$2, () => _open(context, t.$2)),
                ],
              ),
            ],
          )),
          const SizedBox(height: 24),
        ],
      ),
    );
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

  Widget _header(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.of(context).padding.top + 24, 16, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(children: [
        Row(children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: Colors.deepPurple,
            child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 36, color: Colors.white)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Colors.pinkAccent)),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    color: Colors.blue, borderRadius: BorderRadius.circular(12)),
                child: Text('ID $userId',
                    style: const TextStyle(color: Colors.white)),
              ),
            ]),
          ),
          IconButton(
            icon: const Icon(Icons.edit_square),
            onPressed: () => _open(context, 'Edit Profile'),
          ),
        ]),
        const SizedBox(height: 20),
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _stat(following, 'Following'),
          _stat(visitors, 'Visitors'),
          _stat(followers, 'Followers'),
        ]),
      ]),
    );
  }

  Widget _stat(int n, String label) => Column(children: [
        Text('$n',
            style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.deepPurple)),
        Text(label, style: const TextStyle(color: Colors.grey)),
      ]);

  Widget _vipCard(String title, String btn, List<Color> colors, VoidCallback onTap) {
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
            Text('$btn  ›', style: const TextStyle(color: Colors.white)),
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
          Icon(icon, size: 44, color: Colors.deepPurple),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _gridItem(IconData icon, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
              color: const Color(0xFFF1F1F4),
              borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.all(6),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 30, color: Colors.deepPurple),
            const SizedBox(height: 6),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(fontSize: 12, color: Colors.black54)),
          ]),
        ),
      );
}

/// Shows your existing Coins / Diamonds data.
class WalletPage extends StatelessWidget {
  final int coins;
  final int diamonds;
  const WalletPage({super.key, required this.coins, required this.diamonds});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.monetization_on, color: Colors.amber),
            title: Text('Coins: $coins'),
            subtitle: const Text('Used to send gifts'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.diamond, color: Colors.lightBlue),
            title: Text('Diamonds: $diamonds'),
            subtitle: const Text('Earned from gifts you receive'),
          ),
        ),
      ]),
    );
  }
}

/// Temporary page for every button; replace each with your real screen.
class PlaceholderPage extends StatelessWidget {
  final String title;
  const PlaceholderPage({super.key, required this.title});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(child: Text('$title - coming soon')),
      );
}
