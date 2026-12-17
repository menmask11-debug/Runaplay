import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'inventory_service.dart';
import 'item_card.dart';

class BagScreen extends StatelessWidget {
  const BagScreen({super.key});

  // type (as saved in bag / store_items) -> tab label
  static const tabs = {
    'frame': 'فریم',
    'entry': 'انٹری',
    'vip_frame': 'VIP فریم',
    'profile_page': 'پروفائل پیج',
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
          title: const Text('بیگ'),
          bottom: TabBar(
            isScrollable: true,
            indicatorColor: Colors.amber,
            tabs: tabs.values.map((l) => Tab(text: l)).toList(),
          ),
        ),
        body: StreamBuilder(
          stream: InventoryService.userStream(uid),
          builder: (context, userSnap) {
            final equipped = (userSnap.data?.data()?['equipped'] as Map?) ?? {};
            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: InventoryService.bagItems(uid),
              builder: (context, snap) {
                if (snap.hasError) {
                  return const Center(child: Text('لوڈ کرنے میں مسئلہ آیا'));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final all = snap.data!;
                return TabBarView(
                  children: tabs.keys.map((type) {
                    final items = all.where((e) => e['type'] == type).toList();
                    return _BagGrid(
                        uid: uid, type: type, items: items, equipped: equipped);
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
    if (expiresAt is! Timestamp) return 'مستقل';
    final d = expiresAt.toDate().difference(DateTime.now());
    if (d.inDays >= 1) return '${d.inDays} دن باقی';
    return '${d.inHours.clamp(0, 23)} گھنٹے باقی';
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Center(
          child: Text('بیگ میں کچھ نہیں',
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
          buttonText: isOn ? 'اتاریں' : 'استعمال کریں',
          onPressed: () => isOn
              ? InventoryService.unequip(uid, type)
              : InventoryService.equip(uid, item),
        );
      },
    );
  }
}
