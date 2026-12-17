import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'inventory_service.dart';
import 'item_card.dart';

class StoreScreen extends StatelessWidget {
  const StoreScreen({super.key});

  // type (as saved in store_items) -> tab label
  static const tabs = {
    'frame': 'فریم',
    'entry': 'انٹری',
    'roomlock': 'روم لاک',
  };

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        backgroundColor: const Color(0xFF120F1F),
        appBar: AppBar(
          backgroundColor: const Color(0xFF120F1F),
          title: const Text('اسٹور'),
          actions: [
            StreamBuilder(
              stream: InventoryService.userStream(uid),
              builder: (context, snap) {
                final coins = (snap.data?.data()?['coins'] as num?)?.toInt() ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Chip(
                    avatar: const Icon(Icons.monetization_on,
                        color: Colors.amber, size: 18),
                    label: Text('$coins'),
                  ),
                );
              },
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            indicatorColor: Colors.amber,
            tabs: tabs.values.map((l) => Tab(text: l)).toList(),
          ),
        ),
        body: TabBarView(
          children: tabs.keys.map((t) => _StoreGrid(type: t, uid: uid)).toList(),
        ),
      ),
    );
  }
}

class _StoreGrid extends StatelessWidget {
  final String type;
  final String uid;
  const _StoreGrid({required this.type, required this.uid});

  Future<void> _confirmBuy(BuildContext context, Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('خریداری کی تصدیق'),
        content: Text('"${item['name']}" ${item['price']} کوائنز میں خریدیں؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('منسوخ')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('خریدیں')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await InventoryService.buy(uid, item['id']);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err ?? 'خریداری کامیاب! آئٹم بیگ میں ہے')),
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
              return const Center(child: Text('لوڈ کرنے میں مسئلہ آیا'));
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final items = snap.data!;
            if (items.isEmpty) {
              return const Center(
                  child: Text('ابھی کوئی آئٹم نہیں',
                      style: TextStyle(color: Colors.white60)));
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
                  subtitle:
                      '${item['price']} کوائنز · ${days == 0 ? 'مستقل' : '$days دن'}',
                  buttonText: isOwned && days == 0 ? 'مالک ہیں' : (isOwned ? 'تجدید' : 'خریدیں'),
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
