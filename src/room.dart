import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

const String kAgoraAppId = '817fea9739a84f8da66f6a8ae74ba5cb';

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
  String? _status;
  late String _target;

  bool get _isHost => _user.uid == widget.hostId;
  DocumentReference<Map<String, dynamic>> get _room =>
      _db.collection('rooms').doc(widget.roomId);
  DocumentReference<Map<String, dynamic>> get _me =>
      _room.collection('members').doc(_user.uid);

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
    });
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
      if (_isHost) await _takeMic();
    } catch (e) {
      if (mounted) setState(() => _status = 'Audio error: $e');
    }
  }

  Future<void> _takeMic() async {
    final perm = await Permission.microphone.request();
    if (!perm.isGranted) {
      if (mounted) setState(() => _status = 'Microphone permission needed');
      return;
    }
    await _engine?.updateChannelMediaOptions(const ChannelMediaOptions(
      clientRoleType: ClientRoleType.clientRoleBroadcaster,
      publishMicrophoneTrack: true,
    ));
    await _engine?.muteLocalAudioStream(false);
    await _me.update({'onMic': true});
    if (mounted) {
      setState(() {
        _onMic = true;
        _muted = false;
        _status = null;
      });
    }
  }

  Future<void> _leaveMic() async {
    await _engine?.updateChannelMediaOptions(const ChannelMediaOptions(
      clientRoleType: ClientRoleType.clientRoleAudience,
      publishMicrophoneTrack: false,
    ));
    await _me.update({'onMic': false});
    if (mounted) setState(() => _onMic = false);
  }

  Future<void> _toggleMute() async {
    final next = !_muted;
    await _engine?.muteLocalAudioStream(next);
    if (mounted) setState(() => _muted = next);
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
    _msgCtrl.dispose();
    final engine = _engine;
    if (engine != null) {
      engine.leaveChannel().then((_) => engine.release());
    }
    _me.delete();
    if (_isHost) {
      _room.delete();
    }
    super.dispose();
  }

  Widget _seat(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    final photo = (data['photo'] ?? '') as String;
    return GestureDetector(
      onTap: () => setState(() => _target = d.id),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                width: 2,
                color: _target == d.id ? Colors.amber : Colors.transparent,
              ),
            ),
            child: CircleAvatar(
              radius: 26,
              backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
              child: photo.isEmpty ? const Icon(Icons.person) : null,
            ),
          ),
          SizedBox(
            width: 64,
            child: Text(
              data['name'] ?? '',
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final membersStream = _room.collection('members').snapshots();
    final msgStream = _room
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: membersStream,
            builder: (context, snap) {
              final docs = snap.data?.docs ?? [];
              final onMic =
                  docs.where((d) => d.data()['onMic'] == true).toList();
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                color: Colors.white10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('On mic: ${onMic.length}  •  In room: ${docs.length}'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 14,
                      runSpacing: 10,
                      children: [for (final d in onMic) _seat(d)],
                    ),
                    if (onMic.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                            'Tap a speaker to choose who gets your gift',
                            style:
                                TextStyle(fontSize: 11, color: Colors.grey)),
                      ),
                  ],
                ),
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
                    onPressed: _onMic ? _leaveMic : _takeMic,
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
