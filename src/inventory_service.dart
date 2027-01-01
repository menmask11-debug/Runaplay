import 'level_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore structure:
///   store_items/{itemId}   : name, type, image, price, days (0 = permanent), active
///   users/{uid}            : coins (int), equipped: { <type>: {id, image} }
///   users/{uid}/bag/{id}   : name, type, image, source ('store'|'admin'), expiresAt (null = permanent)
class InventoryService {
  InventoryService._();
  static final _db = FirebaseFirestore.instance;

  static DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);

  static Stream<DocumentSnapshot<Map<String, dynamic>>> userStream(String uid) =>
      _user(uid).snapshots();

  /// Active store items of one type, sorted by price.
  static Stream<List<Map<String, dynamic>>> storeItems(String type) {
    return _db
        .collection('store_items')
        .where('type', isEqualTo: type)
        .where('active', isEqualTo: true)
        .snapshots()
        .map((s) {
      final list = s.docs.map((d) => {...d.data(), 'id': d.id}).toList();
      list.sort((a, b) =>
          ((a['price'] ?? 0) as num).compareTo((b['price'] ?? 0) as num));
      return list;
    });
  }

  /// All non-expired bag items of the user.
  static Stream<List<Map<String, dynamic>>> bagItems(String uid) {
    return _user(uid).collection('bag').snapshots().map((s) {
      final now = DateTime.now();
      return s.docs.map((d) => {...d.data(), 'id': d.id}).where((m) {
        final e = m['expiresAt'];
        return e == null || (e is Timestamp && e.toDate().isAfter(now));
      }).toList();
    });
  }

  /// Returns null on success, or an error message to show the user.
  static Future<String?> buy(String uid, String itemId) async {
    final userRef = _user(uid);
    final itemRef = _db.collection('store_items').doc(itemId);
    final bagRef = userRef.collection('bag').doc(itemId);
    var spent = 0;
    try {
      await _db.runTransaction((tx) async {
        final item = await tx.get(itemRef);
        final user = await tx.get(userRef);
        final bag = await tx.get(bagRef);

        final data = item.data();
        if (data == null || data['active'] != true) {
          throw 'This item is not available';
        }

        final price = (data['price'] as num?)?.toInt() ?? 0;
        final days = (data['days'] as num?)?.toInt() ?? 0;
        final coins = (user.data()?['coins'] as num?)?.toInt() ?? 0;
        if (coins < price) throw 'Not enough coins';

        Timestamp? expires;
        if (days > 0) {
          var base = DateTime.now();
          if (bag.exists) {
            final e = bag.data()?['expiresAt'];
            if (e == null) throw 'You already own this item';
            if (e is Timestamp && e.toDate().isAfter(base)) base = e.toDate();
          }
          expires = Timestamp.fromDate(base.add(Duration(days: days)));
        } else if (bag.exists && bag.data()?['expiresAt'] == null) {
          throw 'You already own this item';
        }

        spent = price;
        tx.update(userRef, {'coins': coins - price});
        tx.set(bagRef, {
          'name': data['name'],
          'type': data['type'],
          'image': data['image'],
          'source': 'store',
          'expiresAt': expires,
          'acquiredAt': FieldValue.serverTimestamp(),
        });
      });
      await addExp(uid, 0, spent);
      return null;
    } catch (e) {
      return e is String ? e : 'Purchase failed, please try again';
    }
  }

  static Future<void> equip(String uid, Map<String, dynamic> item) {
    return _user(uid).update({
      'equipped.${item['type']}': {
        'id': item['id'],
        'image': item['image'],
        'expiresAt': item['expiresAt'],
      },
    });
  }

  static Future<void> unequip(String uid, String type) {
    return _user(uid).update({'equipped.$type': FieldValue.delete()});
  }
}
