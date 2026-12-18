import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'inventory_service.dart';
import 'item_card.dart';

class BagScreen extends StatelessWidget {
  const BagScreen({super.key});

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
          title: const Text('Bag'),
          bottom: TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white54,
            indicatorColor: kPurple,
            tabs: decorationTabs.values.map((l) => Tab(text: l)).toList(),
          ),
        ),
        body: StreamBuilder(
          stream: InventoryService.userStream(uid),
          builder: (context, userSnap) {
            final equipped =
                (userSnap.data?.data()?['equipped'] as Map?) ?? {};
            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: InventoryService.bagItems(uid),
              builder: (context, snap) {
                if (snap.hasError) {
                  return const Center(
                      child: Text('Failed to load',
                          style: TextStyle(color: Colors.white60)));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final all = snap.data!;
                return TabBarView(
                  children: decorationTabs.keys.map((type) {
                    final items = all.where((e) => e['type'] == type).toList();
                    return _BagGrid(
                        uid: uid,
                        type: type,
                        items: items,
                        equipped: equipped);
                  }).toList(),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _BagGrid extends StatelessWidget {
  final String uid;
  final String type;
  final List<Map<String, dynamic>> items;
  final Map equipped;
  const _BagGrid({
    required this.uid,
    required this.type,
    required this.items,
    required this.equipped,
  });

  String _remaining(dynamic expiresAt) {
    if (expiresAt is! Timestamp) return 'Permanent';
    final d = expiresAt.toDate().difference(DateTime.now());
    if (d.inDays >= 1) return '${d.inDays} days left';
    return '${d.inHours.clamp(0, 23)} hours left';
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Center(
          child: Text('Your bag is empty',
              style: TextStyle(color: Colors.white60)));
    }
    final equippedId = (equipped[type] as Map?)?['id'];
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
        final isOn = item['id'] == equippedId;
        return ItemCard(
          name: item['name'] ?? '',
          image: item['image'],
          subtitle: _remaining(item['expiresAt']),
          highlighted: isOn,
          buttonText: isOn ? 'Remove' : 'Use',
          onPressed: () => isOn
              ? InventoryService.unequip(uid, type)
              : InventoryService.equip(uid, item),
        );
      },
    );
  }
}
