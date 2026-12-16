import 'dart:async';
import 'dart:io';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import 'fruit_wheel.dart';
import 'mic_seat_grid.dart';
import 'room_setting_page.dart';

const String kAgoraAppId = '817fea9739a84f8da66f6a8ae74ba5cb';
const int kSeatCount = 10;

class Gift {
  final String name;
  final String emoji;
  final int price;
  const Gift(this.name, this.emoji, this.price);
}

const List<Gift> kGifts = [
  Gift('Rose', '🌹', 10),
  Gift('Heart', '💖', 50),
  Gift('Cake', '🎂', 100),
  Gift('Car', '🏎️', 300),
  Gift('Crown', '👑', 500),
  Gift('Rocket', '🚀', 1000),
];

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
  late String _target;

  bool get _isHost => _user.uid == widget.hostId;
  DocumentReference<Map<String, dynamic>> get _room =>
      _db.collection('rooms').doc(widget.roomId);
  DocumentReference<Map<String, dynamic>> get _me =>
      _room.collection('members').doc(_user.uid);

  late final _roomStream = _room.snapshots();
  late final _membersStream = _room.collection('members').snapshots();

  @override
  void initState() {
    super.initState();
    _target = widget.hostId;
    _join();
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
      await _room.collection('messages').add({
        'type': 'gift',
        'uid': _user.uid,
        'name': _user.displayName ?? 'User',
        'text': '${gift.emoji} sent ${gift.name} to $targetName',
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

  Future<void> _openGifts(String targetName) async {
    await showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Gift to $targetName',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final g in kGifts)
                    InkWell(
                      onTap: () {
                        Navigator.pop(c);
                        _sendGift(g, targetName);
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(g.emoji, style: const TextStyle(fontSize: 36)),
                          Text(g.name),
                          Text('🪙 ${g.price}'),
                        ],
                      ),
                    ),
                ],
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
          IconButton(
            tooltip: 'Fruit Wheel',
            onPressed: () => openFruitWheel(context),
            icon: const Icon(Icons.casino),
          ),
          if (_isHost)
            IconButton(
              tooltip: 'Room Setting',
              onPressed: _openSettings,
              icon: const Icon(Icons.settings),
            ),
        ],
      ),
      body: Column(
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
                    if (n >= 1 && n <= kSeatCount) seats[n - 1].locked = true;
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
                      final photo = (m['photo'] ?? '') as String;
                      seat.userId = d.id;
                      seat.userName = (m['name'] ?? '') as String;
                      seat.avatarUrl = photo.isEmpty ? null : photo;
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
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: gift
                          ? Text('${m['name']}: ${m['text']}',
                              style: const TextStyle(
                                  color: Colors.amber,
                                  fontWeight: FontWeight.bold))
                          : Text('${m['name']}: ${m['text']}'),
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
                      icon: Icon(_muted ? Icons.volume_off : Icons.volume_up),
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
                      final snap =
                          await _room.collection('members').doc(_target).get();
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
    );
  }
}
