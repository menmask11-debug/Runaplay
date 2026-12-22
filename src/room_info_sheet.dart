import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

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

/// اونر = تاج، ایڈمن = شیلڈ، ممبر = انسان
Widget roleTag(Map<String, dynamic> p, String hostId, String uid,
    {double size = 14}) {
  final IconData icon;
  final Color color;
  if (uid == hostId) {
    icon = Icons.workspace_premium;
    color = const Color(0xFFFFB300);
  } else if (_ids(p, 'admins').contains(uid)) {
    icon = Icons.shield;
    color = const Color(0xFF29B6F6);
  } else if (_ids(p, 'joined').contains(uid)) {
    icon = Icons.person;
    color = const Color(0xFF66BB6A);
  } else {
    return const SizedBox.shrink();
  }
  return Container(
    margin: const EdgeInsets.only(left: 3),
    padding: const EdgeInsets.all(2),
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: Icon(icon, size: size, color: Colors.white),
  );
}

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

void showRoomInfo(
  BuildContext context, {
  required String hostId,
  required String name,
  required String roomNumber,
}) {
  final me = FirebaseAuth.instance.currentUser!.uid;
  final isOwner = me == hostId;
  final ref = roomProfile(hostId);

  Future<void> editAnnouncement(BuildContext c, String current) async {
    var text = current;
    final result = await showDialog<String>(
      context: c,
      builder: (d) => AlertDialog(
        title: const Text('Announcement'),
        content: TextFormField(
          initialValue: current,
          maxLength: 200,
          maxLines: 3,
          onChanged: (v) => text = v,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(d, text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (result != null) {
      await ref.set({'announcement': result}, SetOptions(merge: true));
    }
  }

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
          title: Row(children: [
            Flexible(
                child: Text('${u['name'] ?? 'User'}',
                    overflow: TextOverflow.ellipsis)),
            roleTag(p, hostId, uid),
          ]),
          subtitle: Text('${u['displayId'] ?? ''}'),
          trailing: isOwner && uid != hostId
              ? TextButton(
                  onPressed: () => ref.set({
                    'admins': admin
                        ? FieldValue.arrayRemove([uid])
                        : FieldValue.arrayUnion([uid]),
                  }, SetOptions(merge: true)),
                  child: Text(admin ? 'Remove admin' : 'Make admin'),
                )
              : null,
        );
      },
    );
  }

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFFFCF3FF),
    builder: (c) => SizedBox(
      height: MediaQuery.of(c).size.height * 0.65,
      child: DefaultTabController(
        length: 2,
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: ref.snapshots(),
          builder: (context, s) {
            final p = s.data?.data() ?? <String, dynamic>{};
            final admins = _ids(p, 'admins').where((e) => e != hostId).toList();
            final members = _ids(p, 'joined')
                .where((e) => e != hostId && !admins.contains(e))
                .toList();
            Widget head(String t) => Padding(
                  padding: const EdgeInsets.all(8),
                  child: Center(
                      child: Text(t,
                          style: const TextStyle(color: Colors.black54))),
                );
            return Column(
              children: [
                const SizedBox(height: 16),
                Text(name,
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.bold)),
                Text('ID : $roomNumber',
                    style: const TextStyle(color: Colors.black45)),
                const TabBar(tabs: [Tab(text: 'Profile'), Tab(text: 'Member')]),
                Expanded(
                  child: TabBarView(
                    children: [
                      ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          Container(
                            height: 110,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              gradient: const LinearGradient(colors: [
                                Color(0xFF8D4B00),
                                Color(0xFFFFB300)
                              ]),
                            ),
                            child: const Text('🏆 Room Reward',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold)),
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Announcement'),
                            subtitle: Text(announcementOf(p)),
                            trailing: isOwner
                                ? IconButton(
                                    icon: const Icon(Icons.edit),
                                    onPressed: () => editAnnouncement(
                                        context, announcementOf(p)),
                                  )
                                : null,
                          ),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Room Value',
                                  style: TextStyle(
                                      color: Colors.orange,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                              Text('LV 0'),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const LinearProgressIndicator(
                              value: 0, minHeight: 8),
                        ],
                      ),
                      ListView(
                        children: [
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
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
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
