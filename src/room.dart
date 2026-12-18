import 'dart:async';
import 'dart:io';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import 'equipped_frame.dart';
import 'mic_seat_grid.dart';
import 'rainbow_text.dart';
import 'room_setting_page.dart';

const String kAgoraAppId = '817fea9739a84f8da66f6a8ae74ba5cb';
const int kSeatCount = 10;

/// Gift categories, in the same order as the admin panel's "Gifts" tab.
const List<List<String>> kGiftTabs = [
  ['gift', 'Gift'],
  ['cp', 'CP'],
  ['lucky', 'Lucky'],
  ['exclusive', 'Exclusive'],
];

class Gift {
  final String id;
  final String name;
  final String emoji;
  final int price;
  final String category;
  final String? imageUrl;
  const Gift(
    this.name,
    this.emoji,
    this.price, {
    this.id = '',
    this.category = 'gift',
    this.imageUrl,
  });

  /// Builds a gift from a document of the Firestore `gifts` collection.
  factory Gift.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    final img = (m['imageUrl'] ?? '') as String;
    return Gift(
      (m['name'] ?? '') as String,
      '',
      ((m['price'] ?? 0) as num).toInt(),
      id: d.id,
      category: (m['category'] ?? 'gift') as String,
      imageUrl: img.isEmpty ? null : img,
    );
  }
}

class RoomScreen extends StatefulWidget {
  final String roomId;
  final String title;
  final String hostId;
  const RoomScreen({
    super.key,
    required this.roomId,
    required this.title,
    required this.hostId,
  });

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  final _db = FirebaseFirestore.instance;
  final _user = FirebaseAuth.instance.currentUser!;
  final _msgCtrl = TextEditingController();
  RtcEngine? _engine;
  bool _onMic = false;
  bool _muted = false;
  int? _mySeat;
  String? _status;
  String? _uploadedCover;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _meSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _giftSub;
  Timer? _fxTimer;
  String? _fxImage;
  String? _fxEmoji;
  String? _fxText;
  late String _target;

  bool get _isHost => _user.uid == widget.hostId;
  DocumentReference<Map<String, dynamic>> get _room =>
      _db.collection('rooms').doc(widget.roomId);
  DocumentReference<Map<String, dynamic>> get _me =>
      _room.collection('members').doc(_user.uid);

  late final _roomStream = _room.snapshots();
  late final _membersStream = _room.collection('members').snapshots();
  late final _giftsStream =
      _db.collection('gifts').where('active', isEqualTo: true).snapshots();

  // ہر ممبر کا users/{uid} ڈیٹا (فریم اور تازہ تصویر کے لیے)
  final Map<String, Map<String, dynamic>> _userCache = {};
  final Set<String> _userSubs = {};
  final List<StreamSubscription> _userListeners = [];

  /// ہر ممبر کا users/{uid} لائیو سنتا ہے
  void _watchUser(String uid) {
    if (_userSubs.contains(uid)) return;
    _userSubs.add(uid);
    _userListeners
        .add(_db.collection('users').doc(uid).snapshots().listen((s) {
      if (!mounted) return;
      setState(() => _userCache[uid] = s.data() ?? {});
    }));
  }

  @override
  void initState() {
    super.initState();
    _target = widget.hostId;
    _listenGiftEffects();
    _join();
  }

  /// Shows a big gift animation for every new gift sent in the room.
  void _listenGiftEffects() {
    var first = true;
    _giftSub = _room
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(1)
        .snapshots()
        .listen((s) {
      if (first) {
        first = false; // ignore the message that was already there
        return;
      }
      for (final c in s.docChanges) {
        if (c.type != DocumentChangeType.added) continue;
        final m = c.doc.data();
        if (m != null && m['type'] == 'gift') _showEffect(m);
      }
    });
  }

  void _showEffect(Map<String, dynamic> m) {
    if (!mounted) return;
    final img = (m['giftImage'] ?? '') as String;
    setState(() {
      _fxImage = img.isEmpty ? null : img;
      _fxEmoji = (m['giftEmoji'] ?? '🎁') as String;
      _fxText = '${m['name']}: ${m['text']}';
    });
    _fxTimer?.cancel();
    _fxTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _fxImage = null;
          _fxEmoji = null;
          _fxText = null;
        });
      }
    });
  }

  Future<void> _join() async {
    await _me.set({
      'name': _user.displayName ?? 'User',
      'photo': _user.photoURL ?? '',
      'onMic': false,
      'muted': false,
    });
    _meSub = _me.snapshots().listen(_onMeChanged);
    try {
      final engine = createAgoraRtcEngine();
      _engine = engine;
      await engine.initialize(const RtcEngineContext(
        appId: kAgoraAppId,
        channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
      ));
      await engine.enableAudio();
      await engine.joinChannel(
        token: '',
        channelId: widget.roomId,
        uid: 0,
        options: const ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleAudience,
          channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
          autoSubscribeAudio: true,
          publishMicrophoneTrack: false,
        ),
      );
      if (_isHost) await _takeSeat(1);
    } catch (e) {
      if (mounted) setState(() => _status = 'Audio error: $e');
    }
  }

  // If the host removes me from the mic, stop publishing on this device.
  void _onMeChanged(DocumentSnapshot<Map<String, dynamic>> s) {
    if (!s.exists) return;
    final on = s.data()?['onMic'] == true;
    if (!on && _mySeat != null) {
      _mySeat = null;
      _stopPublishing();
      if (mounted) setState(() => _onMic = false);
    }
  }

  Future<void> _startPublishing() async {
    await _engine?.updateChannelMediaOptions(const ChannelMediaOptions(
      clientRoleType: ClientRoleType.clientRoleBroadcaster,
      publishMicrophoneTrack: true,
    ));
    await _engine?.muteLocalAudioStream(false);
  }

  Future<void> _stopPublishing() async {
    await _engine?.updateChannelMediaOptions(const ChannelMediaOptions(
      clientRoleType: ClientRoleType.clientRoleAudience,
      publishMicrophoneTrack: false,
    ));
  }

  /// Claims a seat (a specific one, or the first free one) in a transaction
  /// so two people can never take the same seat. Returns the seat number.
  Future<int?> _claimSeat(int? wanted) async {
    final perm = await Permission.microphone.request();
    if (!perm.isGranted) {
      if (mounted) setState(() => _status = 'Microphone permission needed');
      return null;
    }
    final previous = _mySeat;
    try {
      return await _db.runTransaction<int>((tx) async {
        final snap = await tx.get(_room);
        final data = snap.data() ?? {};
        if (!_isHost && (data['micPermission'] ?? 'All') == 'Host only') {
          throw 'Only the host can take the mic';
        }
        final locked = ((data['lockedSeats'] ?? const []) as List)
            .map((e) => (e as num).toInt())
            .toSet();
        final seats = Map<String, dynamic>.from((data['seats'] ?? const {}) as Map);

        // Seats whose owner already left without clearing them count as free.
        final stale = <int>{};
        for (final e in seats.entries) {
          final n = int.tryParse(e.key);
          if (n == null) continue;
          final m = await tx.get(_room.collection('members').doc('${e.value}'));
          if (!m.exists || m.data()?['seat'] != n) stale.add(n);
        }

        bool free(int n) =>
            !locked.contains(n) &&
            (seats['$n'] == null || seats['$n'] == _user.uid || stale.contains(n));

        int? pick = wanted;
        if (pick != null) {
          if (!free(pick)) throw 'Seat is not available';
        } else {
          for (var n = 1; n <= kSeatCount; n++) {
            if (free(n)) {
              pick = n;
              break;
            }
          }
          if (pick == null) throw 'No free seat';
        }

        final updates = <String, dynamic>{'seats.$pick': _user.uid};
        if (previous != null && previous != pick) {
          updates['seats.$previous'] = FieldValue.delete();
        }
        tx.update(_room, updates);
        tx.update(_me, {'onMic': true, 'seat': pick, 'muted': false});
        return pick;
      });
    } catch (e) {
      _toast(e.toString());
      return null;
    }
  }

  Future<void> _clearSeatKey(int n) async {
    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(_room);
        final seats = (snap.data()?['seats'] ?? const {}) as Map;
        if (seats['$n'] == _user.uid) {
          tx.update(_room, {'seats.$n': FieldValue.delete()});
        }
      });
    } catch (_) {}
  }

  Future<void> _takeSeat([int? wanted]) async {
    final seat = await _claimSeat(wanted);
    if (seat == null) return;
    await _startPublishing();
    if (mounted) {
      setState(() {
        _mySeat = seat;
        _onMic = true;
        _muted = false;
        _status = null;
      });
    }
  }

  Future<void> _leaveMic() async {
    final n = _mySeat;
    _mySeat = null;
    await _stopPublishing();
    if (n != null) await _clearSeatKey(n);
    await _me.update({
      'onMic': false,
      'muted': false,
      'seat': FieldValue.delete(),
    });
    if (mounted) setState(() => _onMic = false);
  }

  Future<void> _toggleMute() async {
    final next = !_muted;
    await _engine?.muteLocalAudioStream(next);
    await _me.update({'muted': next});
    if (mounted) setState(() => _muted = next);
  }

  void _onTapSeat(MicSeat s) {
    if (!s.isEmpty) {
      setState(() => _target = s.userId!);
      return;
    }
    if (s.locked) {
      _toast('This seat is locked');
      return;
    }
    _takeSeat(s.number);
  }

  Future<void> _onLongPressSeat(MicSeat s) async {
    if (!_isHost) return;
    final isMe = s.userId == _user.uid;
    final canRemove = !s.isEmpty && !isMe;
    final canLock = s.isEmpty;
    if (!canRemove && !canLock) return;

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canRemove)
              ListTile(
                leading: const Icon(Icons.mic_off),
                title: const Text('Remove from mic'),
                onTap: () => Navigator.pop(c, 'remove'),
              ),
            if (canLock)
              ListTile(
                leading: Icon(s.locked ? Icons.lock_open : Icons.lock),
                title: Text(s.locked ? 'Unlock seat' : 'Lock seat'),
                onTap: () => Navigator.pop(c, s.locked ? 'unlock' : 'lock'),
              ),
          ],
        ),
      ),
    );
    if (action == null) return;

    try {
      if (action == 'lock') {
        await _room.update({'lockedSeats': FieldValue.arrayUnion([s.number])});
      } else if (action == 'unlock') {
        await _room.update({'lockedSeats': FieldValue.arrayRemove([s.number])});
      } else if (action == 'remove' && s.userId != null) {
        final batch = _db.batch();
        batch.update(_room, {'seats.${s.number}': FieldValue.delete()});
        batch.update(_room.collection('members').doc(s.userId), {
          'onMic': false,
          'muted': false,
          'seat': FieldValue.delete(),
        });
        await batch.commit();
      }
    } catch (e) {
      _toast(e.toString());
    }
  }

  Future<void> _openSettings() async {
    final snap = await _room.get();
    final d = snap.data() ?? {};
    final settings = RoomSettings(
      name: (d['title'] ?? widget.title) as String,
      announcement: (d['announcement'] ?? '') as String,
      memberFee: ((d['memberFee'] ?? 0) as num).toInt(),
      micPermission: (d['micPermission'] ?? 'All') as String,
      coverUrl: d['coverUrl'] as String?,
    );
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomSettingPage(
          settings: settings,
          onChanged: _saveSettings,
        ),
      ),
    );
  }

  Future<void> _saveSettings(RoomSettings s) async {
    try {
      await _room.update({
        'title': s.name,
        'announcement': s.announcement,
        'memberFee': s.memberFee,
        'micPermission': s.micPermission,
      });
      final path = s.coverPath;
      if (path != null && path != _uploadedCover) {
        final ref =
            FirebaseStorage.instance.ref('rooms/${widget.roomId}/cover.jpg');
        await ref.putFile(File(path));
        final url = await ref.getDownloadURL();
        s.coverUrl = url;
        _uploadedCover = path;
        await _room.update({'coverUrl': url});
      }
    } catch (e) {
      _toast('Could not save: $e');
    }
  }

  Future<void> _sendText() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _msgCtrl.clear();
    await _room.collection('messages').add({
      'type': 'text',
      'uid': _user.uid,
      'name': _user.displayName ?? 'User',
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _sendGift(Gift gift, String targetName) async {
    if (_target == _user.uid) {
      _toast('You cannot gift yourself');
      return;
    }
    final me = _db.collection('users').doc(_user.uid);
    final to = _db.collection('users').doc(_target);
    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(me);
        final coins = ((snap.data()?['coins'] ?? 0) as num).toInt();
        if (coins < gift.price) throw 'Not enough coins';
        tx.update(me, {'coins': coins - gift.price});
        tx.set(
            to,
            {'diamonds': FieldValue.increment((gift.price * 0.5).floor())},
            SetOptions(merge: true));
      });
      final icon = gift.emoji.isEmpty ? '🎁' : gift.emoji;
      await _room.collection('messages').add({
        'type': 'gift',
        'uid': _user.uid,
        'name': _user.displayName ?? 'User',
        'text': '$icon sent ${gift.name} to $targetName',
        'giftEmoji': icon,
        'giftImage': gift.imageUrl ?? '',
        'giftCategory': gift.category,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _toast(e.toString());
    }
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Widget _giftTile(Gift g, BuildContext sheet, String targetName) {
    return InkWell(
      onTap: () {
        Navigator.pop(sheet);
        _sendGift(g, targetName);
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (g.imageUrl != null)
            Image.network(
              g.imageUrl!,
              width: 48,
              height: 48,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) =>
                  const Text('🎁', style: TextStyle(fontSize: 36)),
            )
          else
            Text(g.emoji.isEmpty ? '🎁' : g.emoji,
                style: const TextStyle(fontSize: 36)),
          const SizedBox(height: 4),
          Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('🪙 ${g.price}'),
        ],
      ),
    );
  }

  Future<void> _openGifts(String targetName) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SizedBox(
          height: 420,
          child: DefaultTabController(
            length: kGiftTabs.length,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text('Gift to $targetName',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                TabBar(tabs: [for (final t in kGiftTabs) Tab(text: t[1])]),
                Expanded(
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _giftsStream,
                    builder: (context, snap) {
                      final remote = (snap.data?.docs ?? [])
                          .map(Gift.fromDoc)
                          .toList();
                      final orders = <String, num>{
                        for (final d in snap.data?.docs ?? [])
                          d.id: (d.data()['order'] ?? 0) as num,
                      };
                      remote.sort((a, b) => (orders[a.id] ?? 0)
                          .compareTo(orders[b.id] ?? 0));
                      return TabBarView(
                        children: [
                          for (final t in kGiftTabs)
                            Builder(builder: (_) {
                              final list = <Gift>[
                                ...remote.where((g) => g.category == t[0]),
                              ];
                              if (list.isEmpty) {
                                return const Center(
                                    child: Text('No gifts yet'));
                              }
                              return GridView.count(
                                crossAxisCount: 3,
                                padding: const EdgeInsets.all(8),
                                children: [
                                  for (final g in list)
                                    _giftTile(g, c, targetName),
                                ],
                              );
                            }),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _giftEffect() {
    if (_fxText == null) return const SizedBox.shrink();
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          color: Colors.black45,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_fxImage != null)
                Image.network(
                  _fxImage!,
                  width: 180,
                  height: 180,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Text(_fxEmoji ?? '🎁',
                      style: const TextStyle(fontSize: 110)),
                )
              else
                Text(_fxEmoji ?? '🎁', style: const TextStyle(fontSize: 110)),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  _fxText!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.amber,
                      fontSize: 16,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _meSub?.cancel();
    for (final l in _userListeners) {
      l.cancel();
    }
    _giftSub?.cancel();
    _fxTimer?.cancel();
    _msgCtrl.dispose();
    final engine = _engine;
    if (engine != null) {
      engine.leaveChannel().then((_) => engine.release());
    }
    final n = _mySeat;
    if (n != null) _clearSeatKey(n);
    _me.delete();
    if (_isHost) {
      _room.delete();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final msgStream = _room
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();

    return Scaffold(
      appBar: AppBar(
        title: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _roomStream,
          builder: (context, snap) =>
              Text((snap.data?.data()?['title'] ?? widget.title) as String),
        ),
        actions: [
          if (_isHost)
            IconButton(
              tooltip: 'Room Setting',
              onPressed: _openSettings,
              icon: const Icon(Icons.settings),
            ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: _roomStream,
                builder: (context, roomSnap) {
                  final room = roomSnap.data?.data() ?? {};
                  final locked = ((room['lockedSeats'] ?? const []) as List)
                      .map((e) => (e as num).toInt())
                      .toSet();
                  final announcement = (room['announcement'] ?? '') as String;

                  return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _membersStream,
                    builder: (context, snap) {
                      final docs = snap.data?.docs ?? [];
                      final seats = emptySeats(kSeatCount);
                      for (final n in locked) {
                        if (n >= 1 && n <= kSeatCount) {
                          seats[n - 1].locked = true;
                        }
                      }
                      var onMicCount = 0;
                      for (final d in docs) {
                        final m = d.data();
                        final n = (m['seat'] as num?)?.toInt();
                        if (m['onMic'] == true &&
                            n != null &&
                            n >= 1 &&
                            n <= kSeatCount) {
                          final seat = seats[n - 1];

                          // users/{uid} سے تازہ نام، تصویر اور فریم
                          _watchUser(d.id);
                          final u = _userCache[d.id] ?? {};
                          final savedPhoto =
                              ((u['photoUrl'] ?? '') as String).trim();
                          final savedName =
                              ((u['name'] ?? '') as String).trim();
                          final photo = savedPhoto.isNotEmpty
                              ? savedPhoto
                              : (m['photo'] ?? '') as String;

                          seat.userId = d.id;
                          seat.userName = savedName.isNotEmpty
                              ? savedName
                              : (m['name'] ?? '') as String;
                          seat.avatarUrl = photo.isEmpty ? null : photo;
                          seat.frameUrl = frameUrlFrom(u);
                          seat.displayId = u['displayId'];
                          seat.muted = m['muted'] == true;
                          onMicCount++;
                        }
                      }

                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        color: Colors.white10,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                'On mic: $onMicCount  •  In room: ${docs.length}'),
                            if (announcement.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text('📢 $announcement',
                                    style: const TextStyle(
                                        fontSize: 12, color: Colors.amber)),
                              ),
                            const SizedBox(height: 8),
                            MicSeatGrid(
                              seats: seats,
                              selectedUserId: _target,
                              onTapSeat: _onTapSeat,
                              onLongPressSeat: _onLongPressSeat,
                            ),
                            if (onMicCount > 0)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Text(
                                    'Tap a speaker to choose who gets your gift',
                                    style: TextStyle(
                                        fontSize: 11, color: Colors.grey)),
                              ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
              if (_status != null)
                Container(
                  width: double.infinity,
                  color: Colors.red.shade900,
                  padding: const EdgeInsets.all(8),
                  child: Text(_status!),
                ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: msgStream,
                  builder: (context, snap) {
                    final docs = snap.data?.docs ?? [];
                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(12),
                      itemCount: docs.length,
                      itemBuilder: (context, i) {
                        final m = docs[i].data();
                        final gift = m['type'] == 'gift';
                        final uid = (m['uid'] ?? '') as String;
                        if (uid.isNotEmpty) _watchUser(uid);
                        final special =
                            isSpecialId(_userCache[uid]?['displayId']);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: gift
                              ? Text('${m['name']}: ${m['text']}',
                                  style: const TextStyle(
                                      color: Colors.amber,
                                      fontWeight: FontWeight.bold))
                              : Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Flexible(
                                      child: RainbowText('${m['name']}',
                                          enabled: special),
                                    ),
                                    Expanded(child: Text(': ${m['text']}')),
                                  ],
                                ),
                        );
                      },
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: _onMic ? 'Leave mic' : 'Take mic',
                        onPressed: _onMic ? _leaveMic : () => _takeSeat(),
                        icon: Icon(_onMic ? Icons.mic_off : Icons.mic_none),
                      ),
                      if (_onMic)
                        IconButton(
                          tooltip: 'Mute',
                          onPressed: _toggleMute,
                          icon: Icon(
                              _muted ? Icons.volume_off : Icons.volume_up),
                        ),
                      Expanded(
                        child: TextField(
                          controller: _msgCtrl,
                          onSubmitted: (_) => _sendText(),
                          decoration: const InputDecoration(
                            hintText: 'Say something...',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      IconButton(
                          onPressed: _sendText, icon: const Icon(Icons.send)),
                      IconButton(
                        onPressed: () async {
                          final snap = await _room
                              .collection('members')
                              .doc(_target)
                              .get();
                          final name = snap.data()?['name'] ??
                              (_target == widget.hostId ? 'Host' : 'User');
                          await _openGifts(name);
                        },
                        icon: const Text('🎁', style: TextStyle(fontSize: 24)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          _giftEffect(),
        ],
      ),
    );
  }
}
