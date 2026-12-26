import 'dart:convert';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'inline_edit.dart';
import 'level_service.dart';
import 'room_reward_screen.dart';

const String kDefaultAnnouncement =
    "Welcome everyone! Let's chat and have fun together.";

/// روم کا مستقل ڈیٹا (روم بند ہونے پر بھی محفوظ رہتا ہے)
DocumentReference<Map<String, dynamic>> roomProfile(String hostId) =>
    FirebaseFirestore.instance.collection('room_profiles').doc(hostId);

String announcementOf(Map<String, dynamic> p) {
  final a = (p['announcement'] ?? '').toString().trim();
  return a.isEmpty ? kDefaultAnnouncement : a;
}

List<String> _ids(Map<String, dynamic> p, String key) =>
    ((p[key] ?? const []) as List).map((e) => '$e').toList();

/// دل: دبانے پر لال = Favorite، دوبارہ دبانے پر پھیکا
class FavoriteHeart extends StatefulWidget {
  final String hostId;
  const FavoriteHeart({super.key, required this.hostId});

  @override
  State<FavoriteHeart> createState() => _FavoriteHeartState();
}

class _FavoriteHeartState extends State<FavoriteHeart> {
  late final _ref = FirebaseFirestore.instance
      .collection('users')
      .doc(FirebaseAuth.instance.currentUser!.uid)
      .collection('favorite_rooms')
      .doc(widget.hostId);
  late final _stream = _ref.snapshots();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, s) {
        final on = s.data?.exists == true;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => on
              ? _ref.delete()
              : _ref.set({
                  'hostId': widget.hostId,
                  'createdAt': FieldValue.serverTimestamp(),
                }),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(Icons.favorite,
                color: on ? Colors.red : Colors.white38, size: 24),
          ),
        );
      },
    );
  }
}

const _gold = Color(0xFFE3C48A);
const _cream = Color(0xFFF7EFE2);
const _roomLevelBase = 5000000; // LV1 = 50 لاکھ، آگے ہر لیول پر فرق بڑھتا ہے

BoxDecoration _card() => BoxDecoration(
      color: const Color(0x14FFFFFF),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.white24),
    );

void showRoomInfo(
  BuildContext context, {
  required String hostId,
  required String name,
  required String roomNumber,
  String dp = '',
  VoidCallback? onEdit,
}) {
  final me = FirebaseAuth.instance.currentUser!.uid;
  final isOwner = me == hostId;
  final ref = roomProfile(hostId);
  final ImageProvider? image = dp.isEmpty
      ? null
      : dp.startsWith('data:')
          ? MemoryImage(base64Decode(dp.substring(dp.indexOf(',') + 1)))
          : NetworkImage(dp) as ImageProvider;

  Widget userTile(Map<String, dynamic> p, String uid) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      key: ValueKey(uid),
      stream:
          FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
      builder: (context, s) {
        final u = s.data?.data() ?? {};
        final photo = (u['photoUrl'] ?? '').toString();
        final admin = _ids(p, 'admins').contains(uid);
        return ListTile(
          leading: CircleAvatar(
            backgroundImage: photo.isEmpty ? null : NetworkImage(photo),
            child: photo.isEmpty ? const Icon(Icons.person) : null,
          ),
          title: Text('${u['name'] ?? 'User'}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _cream)),
          subtitle: Text('ID: ${u['displayId'] ?? ''}',
              style: const TextStyle(color: Colors.white54)),
          trailing: isOwner && uid != hostId
              ? TextButton(
                  onPressed: () => ref.set({
                    'admins': admin
                        ? FieldValue.arrayRemove([uid])
                        : FieldValue.arrayUnion([uid]),
                  }, SetOptions(merge: true)),
                  child: Text(admin ? 'Remove admin' : 'Make admin',
                      style: const TextStyle(color: _gold)),
                )
              : null,
        );
      },
    );
  }

  Widget profileTab(Map<String, dynamic> p, int count) {
    final value = ((p['value'] ?? 0) as num).toInt();
    final lv = levelFor(value, _roomLevelBase);
    final done = value - levelTotal(lv, _roomLevelBase);
    final need = _roomLevelBase * (lv + 1);
    final max = lv == kMaxLevel;
    const label = TextStyle(color: _gold, fontSize: 14);
    const small = TextStyle(color: Colors.white54, fontSize: 10);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 90),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          decoration: _card(),
          child: IntrinsicHeight(
              child: Row(children: [
            Expanded(
              flex: 7,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Room Value', style: label),
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('LV $lv',
                          style: const TextStyle(
                              color: _cream,
                              fontSize: 15,
                              fontWeight: FontWeight.w700)),
                      Text(max ? 'MAX' : 'LV ${lv + 1}', style: small),
                    ],
                  ),
                  const SizedBox(height: 5),
                  LinearProgressIndicator(
                    value: max ? 1 : (done / need).clamp(0.0, 1.0),
                    minHeight: 3,
                    color: _gold,
                    backgroundColor: Colors.white10,
                  ),
                  const SizedBox(height: 4),
                  Text(max ? '$value' : '$done/$need', style: small),
                ],
              ),
            ),
            const VerticalDivider(width: 30, color: Colors.white24),
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Members', style: label),
                  const SizedBox(height: 8),
                  Text('$count',
                      style: const TextStyle(
                          color: _cream,
                          fontSize: 25,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ])),
        ),
        const SizedBox(height: 16),
        GestureDetector(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => RoomRewardScreen(hostId: hostId))),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset('room_reward.png',
                width: double.infinity, fit: BoxFit.fitWidth),
          ),
        ),
        const SizedBox(height: 18),
        InlineEdit(
          value: announcementOf(p),
          maxLength: 200,
          maxLines: 3,
          onSave: (v) async {
            await ref.set({'announcement': v}, SetOptions(merge: true));
          },
          builder: (field, start) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Announcement',
                style: TextStyle(
                    color: _cream,
                    fontSize: 15,
                    fontWeight: FontWeight.w700)),
            subtitle: field ??
                Text(announcementOf(p),
                    style: const TextStyle(color: Colors.white60)),
            onTap: isOwner ? start : null,
          ),
        ),
      ],
    );
  }

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xF21E1916),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => Theme(
      data: ThemeData.dark(),
      child: Container(
        margin: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        height: math.min(
            466.0,
            MediaQuery.of(c).size.height -
                MediaQuery.of(c).viewInsets.bottom -
                40),
        child: DefaultTabController(
          length: 2,
          child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: ref.snapshots(),
            builder: (context, s) {
              final p = s.data?.data() ?? <String, dynamic>{};
              final admins =
                  _ids(p, 'admins').where((e) => e != hostId).toList();
              final members = _ids(p, 'joined')
                  .where((e) => e != hostId && !admins.contains(e))
                  .toList();
              Widget head(String t) => Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                    child: Text(t,
                        style: const TextStyle(
                            color: _gold, fontWeight: FontWeight.w700)),
                  );
              return Column(children: [
                const SizedBox(height: 11),
                Container(width: 40, height: 3, color: Colors.white38),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 24, 10),
                  child: Row(children: [
                    Container(
                      width: 58,
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFF7B1FA2),
                        borderRadius: BorderRadius.circular(12),
                        image: image == null
                            ? null
                            : DecorationImage(image: image, fit: BoxFit.cover),
                      ),
                      child: image == null
                          ? Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                              style: const TextStyle(fontSize: 30))
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: _cream,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () => Clipboard.setData(
                                ClipboardData(text: roomNumber)),
                            child: Row(children: [
                              Text('ID: $roomNumber',
                                  style:
                                      const TextStyle(color: Colors.white60)),
                              const SizedBox(width: 6),
                              const Icon(Icons.copy,
                                  size: 13, color: Colors.white60),
                            ]),
                          ),
                        ],
                      ),
                    ),
                    if (isOwner && onEdit != null)
                      IconButton(
                        style: IconButton.styleFrom(
                            backgroundColor: Colors.white10),
                        icon: const Icon(Icons.edit_square,
                            color: _cream, size: 19),
                        onPressed: () {
                          Navigator.pop(c);
                          onEdit();
                        },
                      ),
                  ]),
                ),
                const TabBar(
                  labelColor: _gold,
                  unselectedLabelColor: Colors.white54,
                  indicatorColor: _gold,
                  indicatorSize: TabBarIndicatorSize.label,
                  tabs: [Tab(text: 'Profile'), Tab(text: 'Member')],
                ),
                Expanded(
                  child: TabBarView(children: [
                    profileTab(p, 1 + admins.length + members.length),
                    ListView(children: [
                      head('Owner'),
                      userTile(p, hostId),
                      head('Admin'),
                      for (final id in admins) userTile(p, id),
                      head('Member'),
                      for (final id in members) userTile(p, id),
                      if (!isOwner &&
                          !admins.contains(me) &&
                          !members.contains(me))
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: ElevatedButton(
                            onPressed: () => ref.set({
                              'joined': FieldValue.arrayUnion([me]),
                            }, SetOptions(merge: true)),
                            child: const Text('Join as member'),
                          ),
                        ),
                    ]),
                  ]),
                ),
              ]);
            },
          ),
        ),
      ),
    ),
  );
}

/// Home کارڈ کے لیے: 🔥 اور Admin + Member کی گنتی
Widget roomMemberCount(String hostId) {
  return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    stream: roomProfile(hostId).snapshots(),
    builder: (context, s) {
      final p = s.data?.data() ?? <String, dynamic>{};
      final all = {..._ids(p, 'admins'), ..._ids(p, 'joined')}..remove(hostId);
      return Text('🔥 ${all.length}', style: const TextStyle(fontSize: 13));
    },
  );
}
