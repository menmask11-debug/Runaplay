import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'inventory_service.dart';
import 'item_card.dart';

/// کوائن کا آئیکن (coin.png)
Widget _coinIcon(double size) => Image.asset(
      'coin.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );

class StoreScreen extends StatelessWidget {
  const StoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return DefaultTabController(
      length: decorationTabs.length,
      child: Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(
          backgroundColor: kBg,
          foregroundColor: Colors.white,
          title: const Text('Decoration'),
          actions: [
            StreamBuilder(
              stream: InventoryService.userStream(uid),
              builder: (context, snap) {
                final coins =
                    (snap.data?.data()?['coins'] as num?)?.toInt() ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Chip(
                    avatar: _coinIcon(20),
                    label: Text('$coins'),
                  ),
                );
              },
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white54,
            indicatorColor: kPurple,
            tabs: decorationTabs.values.map((l) => Tab(text: l)).toList(),
          ),
        ),
        body: TabBarView(
          children: decorationTabs.keys
              .map((t) => _StoreGrid(type: t, uid: uid))
              .toList(),
        ),
      ),
    );
  }
}

class _StoreGrid extends StatelessWidget {
  final String type;
  final String uid;
  const _StoreGrid({required this.type, required this.uid});

  Future<void> _confirmBuy(
      BuildContext context, Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm purchase'),
        content: Text('Buy "${item['name']}" for ${item['price']} coins?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Buy')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await InventoryService.buy(uid, item['id']);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err ?? 'Purchase successful! The item is in your Bag')),
    );
  }

  Widget _roomLock(
      BuildContext context, Map<String, dynamic> item, bool isOwned) {
    final days = (item['days'] as num?)?.toInt() ?? 0;
    final locked = isOwned && days == 0;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 24),
          const Icon(Icons.lock, size: 150, color: kPurple),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _coinIcon(24),
              const SizedBox(width: 6),
              Text('${item['price']}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold)),
              Text(days == 0 ? '  Permanent' : '  $days days',
                  style: const TextStyle(color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: locked ? null : () => _confirmBuy(context, item),
              style: ElevatedButton.styleFrom(
                backgroundColor: kPurple,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.white12,
              ),
              child: Text(locked ? 'Owned' : 'Buy'),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Room Lock lets you set a password on your room. '
            'Only people who know the password can enter.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, height: 1.6),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: InventoryService.bagItems(uid),
      builder: (context, bagSnap) {
        final owned = (bagSnap.data ?? []).map((e) => e['id']).toSet();
        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: InventoryService.storeItems(type),
          builder: (context, snap) {
            if (snap.hasError) {
              return const Center(
                  child: Text('Failed to load',
                      style: TextStyle(color: Colors.white60)));
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final items = snap.data!;
            if (items.isEmpty) {
              return const Center(
                  child: Text('No items yet',
                      style: TextStyle(color: Colors.white60)));
            }
            if (type == 'roomlock') {
              final item = items.first;
              return _roomLock(context, item, owned.contains(item['id']));
            }
            return GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.72,
              ),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final item = items[i];
                final days = (item['days'] as num?)?.toInt() ?? 0;
                final isOwned = owned.contains(item['id']);
                return ItemCard(
                  name: item['name'] ?? '',
                  image: item['image'],
                  tag: days == 0 ? 'Permanent' : 'Days $days',
                  subtitle: '${item['price']}',
                  buttonText: isOwned && days == 0
                      ? 'Owned'
                      : (isOwned ? 'Renew' : 'Buy'),
                  onPressed: (isOwned && days == 0)
                      ? null
                      : () => _confirmBuy(context, item),
                );
              },
            );
          },
        );
      },
    );
  }
}
