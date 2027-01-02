import 'host_center.dart' show dayKey;
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'level_service.dart';
import 'contribution_sheet.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'equipped_frame.dart';
import 'effects_sheet.dart';
import 'mic_seat_grid.dart';
import 'rainbow_text.dart';
import 'room_setting_page.dart';
import 'room_tools_sheet.dart';
import 'lucky_bag.dart';
import 'leaderboard.dart';
import 'store_screen.dart';
import 'game_panel.dart';
import 'wallet_screen.dart';
import 'room_info_sheet.dart';
import 'main.dart' show HomeScreen;
import 'user_profile_view.dart';

const String kAgoraAppId = 'fd503a14fce6479a8f401c66785f92bb';
const String kTokenServer = 'https://solitary-cake-8d87.menmask11.workers.dev';
const int kSeatCount = 10;

// روم کے رنگ (ریفرنس اسکرین شاٹ کے مطابق)
const Color _kPink = Color(0xFFFF6FC3);
const Color _kGold = Color(0xFFFFC94D);
const Color _kLavender = Color(0xFFD9C2FF);
const Color _kBox = Color(0x663B1F8F);

/// کوائن کا آئیکن (coin.png)
Widget _coinIcon(double size) => Image.asset(
      'coin.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );

/// Gift categories, in the same order as the admin panel's "Gifts" tab.
const List<List<String>> kGiftTabs = [
  ['gift', 'Gift'],
  ['cp', 'CP'],
  ['lucky', 'Lucky Gift'],
  ['exclusive', 'Exclusive'],
];

/// گفٹ بھیجنے کی تعداد کے اختیارات
const List<int> kGiftQty = [1, 7, 17, 77, 177, 777];

/// نیٹ ورک یا base64 (data:) تصویر دکھاتا ہے۔
Widget _netImage(
  String url, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.contain,
  Widget fallback = const SizedBox.shrink(),
}) {
  if (url.isEmpty) return fallback;
  if (url.startsWith('data:')) {
    try {
      final bytes = base64Decode(url.substring(url.indexOf(',') + 1));
      return Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => fallback,
      );
    } catch (_) {
      return fallback;
    }
  }
  return Image.network(
    url,
    width: width,
    height: height,
    fit: fit,
    errorBuilder: (_, __, ___) => fallback,
  );
}

final Map<String, Future<File>> _videoLoads = {};

/// 'fs:id:tukre' wali video Firestore se ek dafa utar kar phone mein rakhta hai.
Future<File> _giftVideoFile(String link) =>
    _videoLoads.putIfAbsent(link, () async {
      try {
        final part = link.split(':');
        final id = part[1];
        final file = File('${Directory.systemTemp.path}/gift_$id.mp4');
        if (await file.exists()) return file;
        final docs = await Future.wait([
          for (var i = 0; i < int.parse(part[2]); i++)
            FirebaseFirestore.instance
                .collection('gift_videos')
                .doc('${id}_$i')
                .get()
        ]);
        final bytes = base64Decode(
            docs.map((d) => d.data()!['data'] as String).join());
        final temp = File('${file.path}.part');
        await temp.writeAsBytes(bytes, flush: true);
        return await temp.rename(file.path);
      } finally {
        Future.microtask(() {
          _videoLoads.remove(link);
        });
      }
    });

/// 900 -> 900, 100000 -> 100K, 1500000 -> 1.5M
String _shortCount(num n) {
  if (n < 1000) return '${n.toInt()}';
  final unit = n < 1000000 ? 1000 : 1000000;
  final tenths = (n * 10) ~/ unit;
  final text =
      tenths % 10 == 0 ? '${tenths ~/ 10}' : '${tenths ~/ 10}.${tenths % 10}';
  return '$text${unit == 1000 ? 'K' : 'M'}';
}

class Gift {
  final String id;
  final String name;
  final String emoji;
  final int price;
  final String category;
  final String? imageUrl;
  final String videoUrl; // admin ka "Animation file link"
  const Gift(
    this.name,
    this.emoji,
    this.price, {
    this.id = '',
    this.category = 'gift',
    this.imageUrl,
    this.videoUrl = '',
  });

  /// Builds a gift from a document of the Firestore `gifts` collection.
  factory Gift.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    final img = (m['imageUrl'] ?? m['image'] ?? '') as String;
    return Gift(
      (m['name'] ?? '') as String,
      '',
      ((m['price'] ?? 0) as num).toInt(),
      id: d.id,
      category: (m['category'] ?? 'gift') as String,
      imageUrl: img.isEmpty ? null : img,
      videoUrl: m['category'] == 'lucky'
          ? ''
          : '${m['animationUrl'] ?? ''}'.trim(),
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
  // ایک وقت میں صرف ایک روم چلتا ہے (Keep کے بعد بھی)
  static _RoomScreenState? _active;
  static Future<void>? _closing;
  final _db = FirebaseFirestore.instance;
  final _user = FirebaseAuth.instance.currentUser!;
  final _msgCtrl = TextEditingController();
  RtcEngine? _engine;
  Timestamp? _joinedAt; // اس سے پرانی چیٹ نہیں دکھتی
  final Map<String, int> _seatGifts = {};
  bool _speaking = false;
  int _quiet = 0;

  /// بولنا شروع یا بند ہونے پر ہی ڈیٹابیس میں لکھتا ہے
  void _setSpeaking(bool loud) {
    if (loud) {
      _quiet = 0;
    } else if (_speaking && ++_quiet < 3) {
      return; // چھوٹے وقفے پر لہر نہ بجھے
    }
    if (loud == _speaking || !mounted) return;
    _speaking = loud;
    _me.update({'speaking': loud}).catchError((_) {});
  }
  bool _onMic = false;
  bool _muted = false;
  bool _noiseOn = false;
  bool _speakerOff = false;
  int _tab = 0; // 0 = All, 1 = Chat, 2 = Gift
  bool _chatOpen = true;
  int? _mySeat;
  String? _status;
  String? _uploadedCover;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _meSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _muteSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _giftSub;
  Set<int> _mutedSeats = {}; // ہوسٹ کی میوٹ کی ہوئی سیٹیں
  bool _inviteOpen = false;
  Timer? _fxTimer;
  VideoPlayerController? _fxVideo;
  String _fxUrl = '';
  int _fxRun = 0;
  OverlayEntry? _fxEntry;
  Timer? _closeTimer;
  Map<String, dynamic> _profile = {};
  StreamSubscription? _profileSub;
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
  late final _msgStream = _room
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots();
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
    _watchUser(widget.hostId);
    _profileSub = roomProfile(widget.hostId).snapshots().listen((s) {
      if (mounted) setState(() => _profile = s.data() ?? {});
    });
    RoomEffects.load().then((_) {
      if (mounted) setState(() {});
    });
    _enter();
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
        if (m != null &&
            m['type'] == 'gift' &&
            RoomEffects.on(RoomEffects.gift)) {
          _showEffect(m);
        }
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
    final video = '${m['giftVideo'] ?? ''}'.trim();
    // combo mein wahi video dobara shuru na ho
    if (video.isNotEmpty && video == _fxUrl) {
      _refreshFx();
      return;
    }
    _stopVideo();
    if (video.startsWith('https://') || video.startsWith('fs:')) {
      _playVideo(video);
    } else {
      if (video.isNotEmpty) _toast('Gift video link must start with https://');
      _endEffectAfter(const Duration(seconds: 3));
    }
    _refreshFx();
  }

  /// Effect ko sab se upar wali tah par rakhta hai.
  void _refreshFx() {
    if (!mounted || _fxText == null) {
      _removeFx();
      return;
    }
    if (_fxEntry == null) {
      _fxEntry = OverlayEntry(
        builder: (_) => Positioned.fill(
          child: IgnorePointer(
            child: Material(
              type: MaterialType.transparency,
              child: Stack(children: [_giftEffect()]),
            ),
          ),
        ),
      );
      Overlay.of(context, rootOverlay: true).insert(_fxEntry!);
    } else {
      _fxEntry!.markNeedsBuild();
    }
  }

  void _removeFx() {
    _fxEntry?.remove();
    _fxEntry = null;
  }

  void _endEffectAfter(Duration time) {
    _fxTimer?.cancel();
    _fxTimer = Timer(time, _endEffect);
  }

  void _endEffect() {
    if (!mounted) return;
    _stopVideo();
    setState(() {
      _fxImage = null;
      _fxEmoji = null;
      _fxText = null;
    });
    _removeFx();
  }

  void _stopVideo() {
    final old = _fxVideo;
    _fxVideo = null;
    _fxUrl = '';
    _fxRun++;
    old?.dispose();
  }

  /// Gift ki video awaz ke sath chalata hai.
  Future<void> _playVideo(String url) async {
    _fxTimer?.cancel();
    _fxUrl = url;
    final run = ++_fxRun;
    // link kharab ya net slow ho to effect atka na rahe
    _endEffectAfter(const Duration(seconds: 20));
    VideoPlayerController? video;
    try {
      // mixWithOthers: room ki voice chalti rahe
      final options = VideoPlayerOptions(mixWithOthers: true);
      if (url.startsWith('fs:')) {
        final file = await _giftVideoFile(url);
        if (!mounted || run != _fxRun) return;
        video = VideoPlayerController.file(file, videoPlayerOptions: options);
      } else {
        video = VideoPlayerController.networkUrl(Uri.parse(url),
            videoPlayerOptions: options);
      }
      _fxVideo = video;
      await video.initialize();
      if (!mounted || _fxVideo != video) return;
      await video.setVolume(1);
      await video.play();
      if (!mounted || _fxVideo != video) return;
      final length = video.value.duration;
      _endEffectAfter(length > const Duration(seconds: 30)
          ? const Duration(seconds: 30)
          : length + const Duration(milliseconds: 300));
      _refreshFx();
    } catch (e) {
      debugPrint('gift video failed: $e');
      if (run != _fxRun) return;
      _toast('Gift video did not play: $e');
      _stopVideo();
      _endEffectAfter(const Duration(seconds: 3));
      _refreshFx();
    }
  }

  /// روم میں داخل ہونے سے پہلے پاس ورڈ چیک (ہوسٹ کے لیے نہیں)۔
  /// نوٹ: یہ بنیادی حفاظت ہے، سخت حفاظت کے لیے Firestore rules چاہئیں۔
  Future<void> _enter() async {
    if (!_isHost) {
      try {
        final snap = await _room.get();
        final pw = (snap.data()?['password'] ?? '') as String;
        if (pw.isNotEmpty) {
          if (!mounted) return;
          final ok = await _askPassword(pw);
          if (!ok) {
            if (mounted) Navigator.of(context).pop();
            return;
          }
        }
      } catch (_) {}
    }
    if (!mounted) return;
    // Keep کیا ہوا پرانا روم ہو تو پہلے اسے بند کریں
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final old = _active;
    _active = this;
    if (old != null && old != this && old.mounted) {
      final route = ModalRoute.of(old.context);
      if (route != null) Navigator.of(context).removeRoute(route);
      WidgetsBinding.instance.scheduleFrame();
      await WidgetsBinding.instance.endOfFrame;
    }
    if (!mounted) return;
    _listenGiftEffects();
    _join();
  }

  Future<bool> _askPassword(String correct) async {
    final c = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Room is locked'),
          content: TextField(
            controller: c,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(
                hintText: 'Enter password', errorText: error),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            TextButton(
              onPressed: () {
                if (c.text == correct) {
                  Navigator.pop(ctx, true);
                } else {
                  setD(() => error = 'Wrong password');
                }
              },
              child: const Text('Enter'),
            ),
          ],
        ),
      ),
    );
    return ok == true;
  }

  // ---------------------------------------------------------------------
  // Room tools مینو
  // ---------------------------------------------------------------------
  Future<void> _openTools() async {
    final key = await showRoomTools(
      context,
      isHost: _isHost,
      noiseOn: _noiseOn,
      onNoiseChanged: _setNoise,
    );
    if (key == null || !mounted) return;
    switch (key) {
      case 'effects':
        showEffectsSheet(context, onChanged: () {
          if (!mounted) return;
          setState(() {
            if (!RoomEffects.on(RoomEffects.gift)) {
              _fxImage = null;
              _stopVideo();
              _removeFx();
            }
          });
        });
        break;
      case 'luckybag':
        showLuckyBag(context, _room);
        break;
      case 'store':
        Navigator.push(
            context, MaterialPageRoute(builder: (_) => StoreScreen()));
        break;
      case 'setting':
        _openSettings();
        break;
      case 'clear':
        _clearMessages();
        break;
      case 'lock':
        _setPassword();
        break;
      case 'mic':
        _pickMicPermission();
        break;
      case 'music':
        _toast(_onMic
            ? 'Music - coming soon'
            : 'Music can only be played after you take the mic');
        break;
      default:
        _toast('Coming soon');
    }
  }

  /// Agora کی AI noise suppression آن / آف کرتا ہے۔
  Future<void> _setNoise(bool v) async {
    if (mounted) setState(() => _noiseOn = v);
    try {
      await _engine?.setAINSMode(
        enabled: v,
        mode: AudioAinsMode.ainsModeBalanced,
      );
      _toast(v ? 'Noise reduction on' : 'Noise reduction off');
    } catch (e) {
      _toast('Noise reduction not available: $e');
    }
  }

  Future<void> _clearMessages() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear messages?'),
        content: const Text('All chat messages in this room will be deleted.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Clear')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final snap = await _room.collection('messages').get();
      for (var i = 0; i < snap.docs.length; i += 400) {
        final batch = _db.batch();
        for (final d in snap.docs.skip(i).take(400)) {
          batch.delete(d.reference);
        }
        await batch.commit();
      }
      _toast('Messages cleared');
    } catch (e) {
      _toast('Could not clear: $e');
    }
  }

  Future<void> _setPassword() async {
    final snap = await _room.get();
    final current = (snap.data()?['password'] ?? '') as String;
    if (!mounted) return;
    final c = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set room password'),
        content: TextField(
          controller: c,
          maxLength: 24,
          autofocus: true,
          decoration: InputDecoration(
              hintText:
                  current.isEmpty ? 'Enter a password' : 'Enter new password'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          if (current.isNotEmpty)
            TextButton(
                onPressed: () => Navigator.pop(ctx, ''),
                child: const Text('Remove lock')),
          TextButton(
            onPressed: () {
              final t = c.text.trim();
              if (t.isNotEmpty) Navigator.pop(ctx, t);
            },
            child: const Text('Done'),
          ),
        ],
      ),
    );
    if (result == null) return;
    try {
      await _room.update({'password': result});
      _toast(result.isEmpty ? 'Lock removed' : 'Room locked');
    } catch (e) {
      _toast('Could not save: $e');
    }
  }

  Future<void> _pickMicPermission() async {
    final snap = await _room.get();
    final current = (snap.data()?['micPermission'] ?? 'All') as String;
    if (!mounted) return;
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final o in const ['All', 'Host only'])
              ListTile(
                title: Text(o),
                trailing: o == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(c, o),
              ),
          ],
        ),
      ),
    );
    if (v == null) return;
    try {
      await _room.update({'micPermission': v});
      _toast('Mic permission: $v');
    } catch (e) {
      _toast('Could not save: $e');
    }
  }

  StreamSubscription? _entrySub;
  Timer? _entryTimer;
  Map<String, dynamic>? _entry; // اس وقت دکھنے والی انٹری پٹی

  void _listenEntries(Timestamp since) {
    _entrySub?.cancel();
    _entrySub = _room
        .collection('messages')
        .where('createdAt', isGreaterThanOrEqualTo: since)
        .orderBy('createdAt', descending: true)
        .limit(10)
        .snapshots()
        .listen((s) {
      for (final c in s.docChanges) {
        final m = c.doc.data();
        if (c.type != DocumentChangeType.added || m?['type'] != 'entry') {
          continue;
        }
        if (!mounted || !RoomEffects.on(RoomEffects.entry)) return;
        setState(() => _entry = m);
        _entryTimer?.cancel();
        _entryTimer = Timer(const Duration(seconds: 4), () {
          if (mounted) setState(() => _entry = null);
        });
      }
    });
  }

  /// SVIP انٹری لگی ہو تو روم میں سب کو پٹی دکھائیں
  Future<void> _announceEntry() async {
    try {
      final d = (await _db.collection('users').doc(_user.uid).get()).data();
      final bar = equippedImage(d, 'entry');
      if (bar == null || (d?['equipped']?['entry']?['id']) != 'svip1_entry') {
        return;
      }
      await _room.collection('messages').add({
        'type': 'entry',
        'uid': _user.uid,
        'name': _user.displayName ?? 'User',
        'bar': bar,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Widget _entryStrip(Map<String, dynamic> m) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        key: ValueKey('${m['uid']}${m['createdAt']}'),
        tween: Tween(begin: 1, end: 0),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOut,
        builder: (context, t, child) => FractionalTranslation(
            translation: Offset(-t, 0), child: child),
        child: AspectRatio(
          aspectRatio: 686 / 180,
          child: LayoutBuilder(
            builder: (context, box) => Stack(children: [
              Positioned.fill(
                child: Image.network('${m['bar']}',
                    fit: BoxFit.fill,
                    errorBuilder: (_, __, ___) => const SizedBox()),
              ),
              Positioned(
                left: box.maxWidth * .21,
                right: box.maxWidth * .31,
                top: box.maxHeight * .38,
                bottom: box.maxHeight * .24,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('${m['name']} entered the room',
                      style: const TextStyle(
                          color: Color(0xFFFFE9A8),
                          fontSize: 16,
                          fontWeight: FontWeight.bold)),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _join() async {
    await _closing;
    if (!mounted) return;
    if (_isHost) {
      try {
        await _room.update({'hostLeftAt': FieldValue.delete()});
      } catch (_) {}
      try {
        final p = await roomProfile(widget.hostId).get();
        final cover = (p.data()?['coverUrl'] ?? '') as String;
        if (cover.isNotEmpty) {
          await _room.update({'coverUrl': cover, 'imageUrl': cover});
        }
      } catch (_) {}
    }
    await _me.set({
      'name': _user.displayName ?? 'User',
      'photo': _user.photoURL ?? '',
      'onMic': false,
      'muted': false,
      'joinedAt': FieldValue.serverTimestamp(),
    });
    // Mine > Visited کے لیے یاد رکھیں
    if (widget.hostId.isNotEmpty) {
      try {
        await _db.collection('users').doc(_user.uid).set({
          'visited': {widget.hostId: FieldValue.serverTimestamp()}
        }, SetOptions(merge: true));
      } catch (_) {}
    }
    Timestamp joinedAt;
    try {
      final joined = await _me.get(const GetOptions(source: Source.server));
      joinedAt = joined.data()?['joinedAt'] as Timestamp? ?? Timestamp.now();
    } catch (_) {
      joinedAt = Timestamp.now();
    }
    if (!mounted) return;
    setState(() => _joinedAt = joinedAt);
    _listenEntries(joinedAt);
    _announceEntry();
    _meSub = _me.snapshots().listen(_onMeChanged);
    _muteSub = _room.snapshots().listen(_onRoomChanged);
    try {
      final engine = createAgoraRtcEngine();
      _engine = engine;
      await engine.initialize(const RtcEngineContext(
        appId: kAgoraAppId,
        channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
      ));
      // آواز کے مسئلے کی وجہ اسکرین پر دکھانے کے لیے
      engine.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (connection, elapsed) {
          if (!mounted) return;
          setState(() => _status = null);
          // مائیک پر پہلے سے ہیں تو دوبارہ publish کریں
          if (_onMic && !_muted) _startPublishing();
        },
        onAudioVolumeIndication:
            (connection, speakers, speakerNumber, totalVolume) {
          // uid 0 = اسی فون کی اپنی آواز
          for (final sp in speakers) {
            if (sp.uid == 0) {
              _setSpeaking(_onMic && !_muted && (sp.volume ?? 0) > 25);
            }
          }
        },
        // ٹوکن ختم ہونے سے پہلے نیا لے لیں
        onTokenPrivilegeWillExpire: (connection, token) async {
          try {
            await engine.renewToken(await _fetchToken());
          } catch (_) {}
        },
        onError: (err, msg) {
          if (mounted) setState(() => _status = 'Audio error: ${err.name} $msg');
        },
        onConnectionStateChanged: (connection, state, reason) {
          if (mounted && state == ConnectionStateType.connectionStateFailed) {
            setState(() => _status = 'Voice connection failed: ${reason.name}');
          }
        },
      ));
      await engine.enableAudio();
      await engine.enableAudioVolumeIndication(
          interval: 300, smooth: 3, reportVad: true);
      // ہر یوزر (ہوسٹ بھی) پہلے صرف سننے والا بن کر داخل ہوتا ہے
      await engine.joinChannel(
        token: await _fetchToken(),
        channelId: widget.roomId, // ہر روم کی الگ آواز
        uid: 0, // Agora ہر یوزر کو الگ نمبر خود دیتا ہے
        options: const ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleAudience,
          channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
          autoSubscribeAudio: true,
          publishMicrophoneTrack: false,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _status = 'Audio error: $e');
    }
  }

  Future<String> _fetchToken() async {
    final idToken = await _user.getIdToken();
    final url = Uri.parse(kTokenServer)
        .replace(queryParameters: {'channel': widget.roomId});
    final res = await http.get(url, headers: {
      'Authorization': 'Bearer $idToken'
    }).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw 'Token server error ${res.statusCode}';
    return jsonDecode(res.body)['token'] as String;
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
    final invite = (s.data()?['invite'] as num?)?.toInt();
    if (invite != null && !_inviteOpen) _showInvite(invite);
  }

  /// سیٹ میوٹ ہو تو اس پر بیٹھے یوزر کا مائیک بند کرتا ہے
  void _onRoomChanged(DocumentSnapshot<Map<String, dynamic>> s) {
    // Owner کے نکلنے کے 3 منٹ بعد روم بند ہوتا ہے
    _closeTimer?.cancel();
    final left = s.data()?['hostLeftAt'] as Timestamp?;
    // پن والا آفیشل روم مالک کے جانے پر بھی کھلا رہتا ہے
    final pinned = (s.data()?['pinCountry'] ?? '').toString().isNotEmpty;
    if (!_isHost && !pinned && left != null) {
      final wait = left
          .toDate()
          .add(const Duration(minutes: 3))
          .difference(DateTime.now());
      _closeTimer = Timer(wait.isNegative ? Duration.zero : wait, () async {
        if (!mounted) return;
        final nav = Navigator.of(context);
        try {
          await _room.delete();
        } catch (_) {}
        nav.popUntil((r) => r.isFirst);
      });
    }
    _mutedSeats = ((s.data()?['mutedSeats'] ?? const []) as List)
        .map((e) => (e as num).toInt())
        .toSet();
    if (_mySeat != null && !_muted && _mutedSeats.contains(_mySeat)) {
      _toggleMute();
    }
  }

  /// ہوسٹ کا بھیجا ہوا مائیک دعوت نامہ
  Future<void> _showInvite(int seat) async {
    if (!mounted) return;
    _inviteOpen = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Mic invitation'),
        content: Text('The host invited you to take mic No.$seat'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Take the Mic')),
        ],
      ),
    );
    try {
      if (!mounted) return;
      await _me.update({'invite': FieldValue.delete()});
      if (ok == true) await _takeSeat(seat, true);
    } finally {
      _inviteOpen = false;
    }
  }

  Future<void> _startPublishing({bool muted = false}) async {
    await _engine?.updateChannelMediaOptions(const ChannelMediaOptions(
      clientRoleType: ClientRoleType.clientRoleBroadcaster,
      publishMicrophoneTrack: true,
    ));
    await _engine?.muteLocalAudioStream(muted);
  }

  Future<void> _stopPublishing() async {
    await _engine?.updateChannelMediaOptions(const ChannelMediaOptions(
      clientRoleType: ClientRoleType.clientRoleAudience,
      publishMicrophoneTrack: false,
    ));
  }

  /// Claims a seat (a specific one, or the first free one) in a transaction
  /// so two people can never take the same seat. Returns the seat number.
  Future<int?> _claimSeat(int? wanted, bool invited) async {
    final perm = await Permission.microphone.request();
    if (!perm.isGranted) {
      if (mounted) setState(() => _status = 'Microphone permission needed');
      return null;
    }
    final previous = _mySeat;
    try {
      // جن سیٹوں والے یوزر جا چکے ہیں وہ ٹرانزیکشن سے پہلے چیک ہوتے ہیں۔
      // ممبرز کا ڈیٹا بار بار بدلتا ہے (بولنے کی لہر)، اس لیے اسے
      // ٹرانزیکشن کے اندر پڑھنے سے "aborted" ایرر آ سکتا ہے۔
      final first = await _room.get();
      final firstSeats = (first.data()?['seats'] ?? const {}) as Map;
      final stale = <String, String>{}; // سیٹ نمبر -> پرانا uid
      for (final e in firstSeats.entries) {
        final n = int.tryParse('${e.key}');
        if (n == null || e.value == _user.uid) continue;
        final m = await _room.collection('members').doc('${e.value}').get();
        if (!m.exists || m.data()?['seat'] != n) {
          stale['$n'] = '${e.value}';
        }
      }

      /// روم کے ڈیٹا سے سیٹ چنتا ہے
      int choose(Map<String, dynamic> data) {
        if (!_isHost &&
            !invited &&
            (data['micPermission'] ?? 'All') == 'Host only') {
          throw 'Only the host can take the mic';
        }
        final locked = ((data['lockedSeats'] ?? const []) as List)
            .map((e) => (e as num).toInt())
            .toSet();
        final seats = (data['seats'] ?? const {}) as Map;

        bool free(int n) =>
            !locked.contains(n) &&
            (seats['$n'] == null ||
                seats['$n'] == _user.uid ||
                seats['$n'] == stale['$n']);

        if (wanted != null) {
          if (!free(wanted)) throw 'Seat is not available';
          return wanted;
        }
        for (var n = 1; n <= kSeatCount; n++) {
          if (free(n)) return n;
        }
        throw 'No free seat';
      }

      Map<String, dynamic> roomUpdates(int pick) => {
            'seats.$pick': _user.uid,
            if (previous != null && previous != pick)
              'seats.$previous': FieldValue.delete(),
          };

      Map<String, dynamic> myUpdates(int pick) =>
          {'onMic': true, 'seat': pick, 'muted': false};

      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          return await _db.runTransaction<int>((tx) async {
            final snap = await tx.get(_room);
            final pick = choose(snap.data() ?? {});
            tx.update(_room, roomUpdates(pick));
            tx.update(_me, myUpdates(pick));
            return pick;
          });
        } on FirebaseException catch (e) {
          if (e.code != 'aborted') rethrow;
          await Future.delayed(Duration(milliseconds: 400 * (attempt + 1)));
        }
      }

      // ٹرانزیکشن پھر بھی فیل ہو تو تازہ ڈیٹا دیکھ کر سیدھا لکھ دیں
      final fresh = await _room.get(const GetOptions(source: Source.server));
      final pick = choose(fresh.data() ?? {});
      final batch = _db.batch();
      batch.update(_room, roomUpdates(pick));
      batch.update(_me, myUpdates(pick));
      await batch.commit();
      return pick;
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

  Future<void> _takeSeat([int? wanted, bool invited = false]) async {
    final seat = await _claimSeat(wanted, invited);
    if (seat == null) return;
    final muted = _mutedSeats.contains(seat);
    await _startPublishing(muted: muted);
    if (muted) await _me.update({'muted': true});
    if (mounted) {
      setState(() {
        _mySeat = seat;
        _onMic = true;
        _muted = muted;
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
    if (!next && !_isHost && _mutedSeats.contains(_mySeat)) {
      _toast('This mic is muted by the host');
      return;
    }
    await _engine?.muteLocalAudioStream(next);
    await _me.update({'muted': next});
    if (mounted) setState(() => _muted = next);
  }

  /// روم کی آواز (سپیکر) بند / چالو
  Future<void> _toggleSpeaker() async {
    final next = !_speakerOff;
    try {
      await _engine?.muteAllRemoteAudioStreams(next);
    } catch (_) {}
    if (mounted) setState(() => _speakerOff = next);
  }

  /// Kisi bhi user (seat ya chat ka naam) ka profile card
  void _openCard(String uid) {
    final mine = uid == _user.uid;
    showUserCard(
      context,
      uid,
      onMention: (name) {
        _msgCtrl.text = '@$name ';
        _msgCtrl.selection =
            TextSelection.collapsed(offset: _msgCtrl.text.length);
        _openChatInput();
      },
      onGift: (name) {
        setState(() => _target = uid);
        _openGifts(name);
      },
      extra: {
        if (mine && _onMic) 'Leave the Mic': () => _leaveMic(),
        if (mine && _onMic)
          (_muted ? 'Unmute' : 'Mute'): () => _toggleMute(),
      },
    );
  }

  void _onTapSeat(MicSeat s) {
    if (!s.isEmpty) {
      // دوسرے یوزر پر ٹیپ کرنے سے گفٹ کے لیے بھی وہی منتخب ہوتا ہے
      setState(() => _target = s.userId!);
      _openCard(s.userId!);
      return;
    }
    _emptySeatSheet(s);
  }

  /// خالی سیٹ پر ٹیپ کرنے سے کھلنے والے آپشن
  Future<void> _emptySeatSheet(MicSeat s) async {
    if (s.locked && !_isHost) {
      _toast('This seat is locked');
      return;
    }
    final seatMuted = _mutedSeats.contains(s.number);

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (c) {
        Widget item(String label, String? value) => ListTile(
              title: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 17),
              ),
              onTap: () => Navigator.pop(c, value),
            );
        Widget box(List<Widget> children) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Material(
                color: const Color(0xFF4A2D52),
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: Column(
                    mainAxisSize: MainAxisSize.min, children: children),
              ),
            );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                box([
                  if (!s.locked) item('Take the Mic', 'take'),
                  if (_isHost) ...[
                    if (!s.locked)
                      item('Invite user to Take the mic', 'invite'),
                    item(s.locked ? 'Unlock the Mic' : 'Lock the Mic', 'lock'),
                    item(seatMuted ? 'Unmute the Mic' : 'Mute the Mic', 'mute'),
                  ],
                ]),
                box([item('Cancel', null)]),
              ],
            ),
          ),
        );
      },
    );
    if (action == null || !mounted) return;

    try {
      if (action == 'take') {
        await _takeSeat(s.number);
      } else if (action == 'invite') {
        await _inviteUser(s.number);
      } else if (action == 'lock') {
        await _room.update({
          'lockedSeats': s.locked
              ? FieldValue.arrayRemove([s.number])
              : FieldValue.arrayUnion([s.number]),
        });
      } else if (action == 'mute') {
        await _room.update({
          'mutedSeats': seatMuted
              ? FieldValue.arrayRemove([s.number])
              : FieldValue.arrayUnion([s.number]),
        });
      }
    } catch (e) {
      _toast(e.toString());
    }
  }

  /// ہوسٹ روم کے کسی سننے والے کو مائیک پر بلاتا ہے
  Future<void> _inviteUser(int seat) async {
    final snap = await _room.collection('members').get();
    final list = snap.docs
        .where((d) => d.id != _user.uid && d.data()['onMic'] != true)
        .toList();
    if (!mounted) return;
    if (list.isEmpty) {
      _toast('No user to invite');
      return;
    }
    final uid = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final d in list)
              ListTile(
                leading: const Icon(Icons.person),
                title: Text((d.data()['name'] ?? 'User').toString()),
                onTap: () => Navigator.pop(c, d.id),
              ),
          ],
        ),
      ),
    );
    if (uid == null) return;
    await _room.collection('members').doc(uid).update({'invite': seat});
    _toast('Invitation sent');
  }

  Future<void> _onLongPressSeat(MicSeat s) async {
    if (!_isHost || s.isEmpty || s.userId == _user.uid) return;

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.mic_off),
              title: const Text('Remove from mic'),
              onTap: () => Navigator.pop(c, 'remove'),
            ),
          ],
        ),
      ),
    );
    if (action != 'remove') return;

    try {
      final batch = _db.batch();
      batch.update(_room, {'seats.${s.number}': FieldValue.delete()});
      batch.update(_room.collection('members').doc(s.userId), {
        'onMic': false,
        'muted': false,
        'seat': FieldValue.delete(),
      });
      await batch.commit();
    } catch (e) {
      _toast(e.toString());
    }
  }

  Future<void> _openSettings() async {
    final snap = await _room.get();
    final d = snap.data() ?? {};
    final settings = RoomSettings(
      name: (d['title'] ?? widget.title) as String,
      announcement: announcementOf(_profile),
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
        // تصویر Firestore میں ہی محفوظ ہوتی ہے (Storage کی ضرورت نہیں)
        final bytes = await File(path).readAsBytes();
        if (bytes.length > 600000) throw 'Image is too large';
        final url = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        await _room.update({'coverUrl': url, 'imageUrl': url});
        s.coverUrl = url;
        _uploadedCover = path;
      }
      // مستقل کاپی: روم دوبارہ بنے تو بھی کور اور اعلان رہیں
      try {
        await roomProfile(widget.hostId).set({
          'announcement': s.announcement,
          if ((s.coverUrl ?? '').isNotEmpty) 'coverUrl': s.coverUrl,
        }, SetOptions(merge: true));
      } catch (_) {}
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

  /// چیٹ لکھنے کی شیٹ (نیچے والے پہلے بٹن سے کھلتی ہے)
  Future<void> _openChatInput() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF3B1F8F),
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    autofocus: true,
                    style: const TextStyle(color: Colors.white),
                    onSubmitted: (_) {
                      Navigator.pop(c);
                      _sendText();
                    },
                    decoration: InputDecoration(
                      hintText: 'Say something...',
                      hintStyle: const TextStyle(color: Colors.white54),
                      isDense: true,
                      filled: true,
                      fillColor: const Color(0x33FFFFFF),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: _kGold),
                  onPressed: () {
                    Navigator.pop(c);
                    _sendText();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// گفٹ بھیجتا ہے۔ کامیاب ہو تو null، ورنہ غلطی کا پیغام لوٹاتا ہے۔
  Future<String?> _sendGift(Gift gift, String targetName, int qty) async {
    final total = gift.price * qty;
    final me = _db.collection('users').doc(_user.uid);
    final to = _db.collection('users').doc(_target);
    try {
      final self = to.id == me.id;
      final reward = (total * 0.5).floor();
      // عام، CP اور Exclusive گفٹ پر 10% کوائن واپس (Lucky کا نظام الگ ہوگا)
      final back = gift.category == 'lucky' ? 0 : total ~/ 10;
      final key = gift.id.isNotEmpty ? gift.id : gift.emoji;
      var family = '';
      await _db.runTransaction((tx) async {
        final mine = (await tx.get(me)).data() ?? {};
        final their = self ? mine : ((await tx.get(to)).data() ?? {});
        final coins = ((mine['coins'] ?? 0) as num).toInt();
        if (coins < total) throw 'Not enough coins';
        family = '${mine['familyId'] ?? ''}';
        // naya gift list ke aakhir mein
        final gifts = List<dynamic>.from(their['receivedGifts'] ?? [])
          ..remove(key)
          ..add(key);
        final got = <String, dynamic>{
          'diamonds': FieldValue.increment(reward),
          'income': {dayKey(): FieldValue.increment(reward)},
          'receivedGifts': gifts,
          'rank': {
            for (final k in periodKeys()) 'r$k': FieldValue.increment(total)
          },
        };
        if (!self) {
          // Charm: gift milne par
          final charm = ((their['charmExp'] ?? 0) as num).toInt() + total;
          got['charmExp'] = charm;
          got['charmLevel'] = levelFor(charm, kLevelKinds[1].$3);
        }
        tx.set(
            me,
            {
              'coins': coins - total + back,
              'lastGiftTo': to.id,
              'lastGiftTotal': total,
              if (self) ...got
            },
            SetOptions(merge: true));
        if (!self) tx.set(to, got, SetOptions(merge: true));
        // ایجنٹ کمیشن: ہوسٹ کی کمائی کا 22%
        final agentUid = '${their['agencyUid'] ?? ''}';
        if (!self && their['isHost'] == true && agentUid.isNotEmpty) {
          final cut = (reward * 0.22).floor();
          tx.set(
              _db.collection('users').doc(agentUid),
              {
                'diamonds': FieldValue.increment(cut),
                'agentIncome': {dayKey(): FieldValue.increment(cut)},
              },
              SetOptions(merge: true));
        }
        // trophy wali ginti
        tx.set(
            _room,
            {
              'rank': {
                for (final k in periodKeys()) 'g$k': FieldValue.increment(total)
              }
            },
            SetOptions(merge: true));
        // Room Value (روم لیول) aur haftawar Room Reward
        tx.set(
            roomProfile(widget.hostId),
            {
              'value': FieldValue.increment(total),
              'week': {periodKeys()[1]: FieldValue.increment(total)},
            },
            SetOptions(merge: true));
      });
      if (family.isNotEmpty) {
        try {
          await _db.collection('families').doc(family).update({
            'weeklyScore': FieldValue.increment(total),
            'monthlyScore': FieldValue.increment(total),
          });
        } catch (e) {
          debugPrint('family score failed: $e');
        }
      }
      await addExp(me.id, 0, total); // Wealth: gift bhejna
      await addGiftToRanks(
          senderId: _user.uid, receiverId: to.id, room: _room, coins: total);
      try {
        await _room
            .collection('members')
            .doc(to.id)
            .update({'giftTotal': FieldValue.increment(total)});
      } catch (_) {} // وصول کنندہ روم میں نہ ہو
      final icon = gift.emoji.isEmpty ? '🎁' : gift.emoji;
      final times = qty > 1 ? ' x$qty' : '';
      await _room.collection('messages').add({
        'type': 'gift',
        'uid': _user.uid,
        'name': _user.displayName ?? 'User',
        'text': '$icon sent ${gift.name}$times to $targetName',
        'giftEmoji': icon,
        'giftImage': gift.imageUrl ?? '',
        'giftVideo': gift.videoUrl,
        'giftCategory': gift.category,
        'giftQty': qty,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  /// گفٹ پینل: نیچے سے کھلنے والی گہری جامنی شیٹ
  Future<void> _openGifts(String targetName) async {
    Gift? selected;
    int qty = 1;
    int tabIndex = 0;
    String? msg;
    bool sending = false;
    bool sheetOpen = true;
    int pending = 0; // dabaye gaye, abhi bheje nahi gaye
    int combo = 0; // is dafa dabaye rakhne ki ginti
    Timer? holdDelay;
    Timer? repeat;
    void release() {
      holdDelay?.cancel();
      repeat?.cancel();
    }

    final balStream = _db.collection('users').doc(_user.uid).snapshots();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black26,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) {
          final screenH = MediaQuery.of(c).size.height;
          final bottomInset = MediaQuery.of(c).padding.bottom;

          Widget tabW(int i) {
            final on = tabIndex == i;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setS(() => tabIndex = i),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(kGiftTabs[i][1],
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                          color: on ? Colors.white : Colors.white38)),
                  const SizedBox(height: 4),
                  Container(
                      width: 10,
                      height: 2,
                      color:
                          on ? const Color(0xFFFFCF4D) : Colors.transparent),
                ]),
              ),
            );
          }

          Widget tile(Gift g) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setS(() {
                selected = g;
                msg = null;
              }),
              child: Stack(children: [
                Column(children: [
                  Expanded(
                    child: Center(
                      child: _netImage(
                        g.imageUrl ?? '',
                        width: 62,
                        height: 62,
                        fallback: Text(g.emoji.isEmpty ? '🎁' : g.emoji,
                            style: const TextStyle(fontSize: 36)),
                      ),
                    ),
                  ),
                  Row(children: [
                    _coinIcon(13),
                    const SizedBox(width: 3),
                    Text('${g.price}',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 11)),
                  ]),
                  const SizedBox(height: 6),
                ]),
                if (selected?.id == g.id)
                  const Positioned(
                    top: 8,
                    right: 8,
                    child: CircleAvatar(
                      radius: 6,
                      backgroundColor: Color(0xFFF3D9A4),
                      child: Icon(Icons.check, size: 9, color: Colors.black87),
                    ),
                  ),
              ]),
            );
          }

          return Container(
            height: math.min(screenH * 0.60, 363 + bottomInset),
            decoration: const BoxDecoration(
              color: Color(0xF5221C2B),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(top: BorderSide(color: Colors.white30)),
            ),
            child: Column(
              children: [
                // اوپر: وصول کنندہ + بند کرنے کا بٹن
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'To $targetName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Color(0xAAD9C2FF), fontSize: 13),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(c),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0x33FFFFFF),
                          ),
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // ٹیبز
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: [
                      for (var i = 0; i < kGiftTabs.length; i++) tabW(i),
                    ],
                  ),
                ),
                // گفٹس کا گرڈ
                Expanded(
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _giftsStream,
                    builder: (context, snap) {
                      final docs = snap.data?.docs ?? [];
                      final orders = <String, num>{
                        for (final d in docs)
                          d.id: (d.data()['order'] ?? 0) as num,
                      };
                      final list = docs
                          .map(Gift.fromDoc)
                          .where((g) => g.category == kGiftTabs[tabIndex][0])
                          .toList()
                        ..sort((a, b) =>
                            (orders[a.id] ?? 0).compareTo(orders[b.id] ?? 0));
                      if (list.isEmpty) {
                        return const Center(
                          child: Text(
                            'No gifts yet',
                            style: TextStyle(color: Colors.white54),
                          ),
                        );
                      }
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 0, 0),
                        itemCount: list.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisExtent: 91,
                        ),
                        itemBuilder: (_, i) => tile(list[i]),
                      );
                    },
                  ),
                ),
                if (msg != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      msg!,
                      style: const TextStyle(
                          color: Color(0xFFFF8A8A), fontSize: 14),
                    ),
                  ),
                // نیچے: بیلنس (بائیں) + تعداد اور Send (دائیں)
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 12 + bottomInset),
                  child: Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          Navigator.pop(c);
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const WalletScreen()));
                        },
                        child: Row(
                          children: [
                            _coinIcon(18),
                            const SizedBox(width: 8),
                            StreamBuilder<
                                DocumentSnapshot<Map<String, dynamic>>>(
                              stream: balStream,
                              builder: (context, s) {
                                final coins =
                                    ((s.data?.data()?['coins'] ?? 0) as num)
                                        .toInt();
                                return Text(
                                  '$coins',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                  ),
                                );
                              },
                            ),
                            const Icon(Icons.chevron_right,
                                color: Colors.white, size: 20),
                          ],
                        ),
                      ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        height: 28,
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                              color: const Color(0xFFFFC53D), width: 1),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PopupMenuButton<int>(
                              color: const Color(0xFF2A1F45),
                              position: PopupMenuPosition.over,
                              onSelected: (v) => setS(() => qty = v),
                              itemBuilder: (_) => [
                                for (final q in kGiftQty)
                                  PopupMenuItem<int>(
                                    value: q,
                                    child: Text(
                                      '$q',
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 18),
                                    ),
                                  ),
                              ],
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '$qty',
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 14),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(Icons.keyboard_arrow_up_rounded,
                                        color: Colors.white, size: 18),
                                  ],
                                ),
                              ),
                            ),
                            Listener(
                              onPointerDown: (_) {
                                final g = selected;
                                if (g == null) {
                                  setS(() => msg = 'Select a gift first');
                                  return;
                                }
                                final count = qty;
                                // jitne tap jama hon, ek hi dafa bhej do
                                Future<void> pump() async {
                                  if (sending) return;
                                  sending = true;
                                  try {
                                    while (pending > 0) {
                                      final doc = await _db
                                          .collection('users')
                                          .doc(_user.uid)
                                          .get();
                                      final have =
                                          ((doc.data()?['coins'] ?? 0) as num)
                                              .toInt();
                                      final cost = g.price * count;
                                      var n = pending;
                                      if (cost > 0 && n > have ~/ cost) {
                                        n = have ~/ cost;
                                      }
                                      if (n <= 0) {
                                        release();
                                        pending = 0;
                                        if (sheetOpen && c.mounted) {
                                          Navigator.pop(c);
                                          Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      const WalletScreen()));
                                        }
                                        break;
                                      }
                                      pending -= n;
                                      final err = await _sendGift(
                                          g, targetName, count * n);
                                      if (err != null) {
                                        release();
                                        pending = 0;
                                        msg = err;
                                      }
                                      if (sheetOpen && c.mounted) setS(() {});
                                    }
                                  } catch (e) {
                                    release();
                                    pending = 0;
                                    msg = '$e';
                                  }
                                  sending = false;
                                  if (sheetOpen && c.mounted) setS(() {});
                                }

                                void add() {
                                  if (!sheetOpen || !c.mounted) {
                                    release();
                                    return;
                                  }
                                  setS(() {
                                    pending++;
                                    combo++;
                                    msg = null;
                                  });
                                  pump();
                                }

                                release();
                                combo = 0;
                                add();
                                holdDelay = Timer(
                                    const Duration(milliseconds: 350), () {
                                  repeat = Timer.periodic(
                                      const Duration(milliseconds: 150),
                                      (_) => add());
                                });
                              },
                              onPointerUp: (_) => release(),
                              onPointerCancel: (_) => release(),
                              child: Container(
                                width: 56,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(colors: [
                                    Color(0xFFFFE08A),
                                    Color(0xFFFFB300)
                                  ]),
                                  borderRadius: BorderRadius.horizontal(
                                    right: Radius.circular(24),
                                  ),
                                ),
                                child: Text(
                                  combo > 1 ? 'x$combo' : 'Send',
                                  style: TextStyle(
                                    color: const Color(0xFF5A3A00)
                                        .withOpacity(sending ? 0.6 : 1),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    sheetOpen = false;
    release();
  }

  Widget _giftEffect() {
    if (_fxText == null) return const SizedBox.shrink();
    final video = _fxVideo;
    if (video != null && video.value.isInitialized) {
      return Positioned.fill(
        child: IgnorePointer(
          child: ColoredBox(
            color: Colors.black54,
            child: Stack(alignment: Alignment.center, children: [
              AspectRatio(
                  aspectRatio: video.value.aspectRatio,
                  child: VideoPlayer(video)),
              Positioned(
                left: 24,
                right: 24,
                bottom: 90,
                child: Text(_fxText!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.amber,
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
              ),
            ]),
          ),
        ),
      );
    }
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          color: Colors.black45,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_fxImage != null)
                _netImage(
                  _fxImage!,
                  width: 180,
                  height: 180,
                  fallback: Text(_fxEmoji ?? '🎁',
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
    _entrySub?.cancel();
    _entryTimer?.cancel();
    if (_active == this) _active = null;
    _meSub?.cancel();
    _muteSub?.cancel();
    for (final l in _userListeners) {
      l.cancel();
    }
    _giftSub?.cancel();
    _fxTimer?.cancel();
    _removeFx();
    _stopVideo();
    _closeTimer?.cancel();
    _profileSub?.cancel();
    _msgCtrl.dispose();
    final engine = _engine;
    if (engine != null) {
      _closing = engine
          .leaveChannel()
          .then((_) => engine.release())
          .catchError((_) {});
    }
    final n = _mySeat;
    if (n != null) _clearSeatKey(n);
    _me.delete();
    if (_isHost) {
      _room.update({'hostLeftAt': FieldValue.serverTimestamp()});
    }
    super.dispose();
  }

  // ---------------------------------------------------------------------
  // UI: ریفرنس اسکرین شاٹ جیسا روم
  // ---------------------------------------------------------------------

  /// چمکدار گول بٹن (سنہری کنارہ + گلو)
  Widget _bubble({
    required Widget child,
    double size = 36,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(
            colors: [Color(0x99FFFFFF), Color(0x55D9C2FF), Color(0x33B38CFF)],
          ),
          border: Border.all(color: const Color(0xFFFFE9A8), width: 2),
          boxShadow: const [
            BoxShadow(color: Color(0x99FFE9A8), blurRadius: 10),
          ],
        ),
        child: child,
      ),
    );
  }

  Widget _avatar(String url, String name, double radius) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0x44FFFFFF),
      backgroundImage: url.isEmpty ? null : NetworkImage(url),
      child: url.isEmpty
          ? Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800),
            )
          : null,
    );
  }

  // روم کی DP لنک بھی ہو سکتی ہے اور data:image بھی
  Widget _roomAvatar(String url, String name, double radius) {
    if (!url.startsWith('data:')) return _avatar(url, name, radius);
    return CircleAvatar(
      radius: radius,
      backgroundImage:
          MemoryImage(base64Decode(url.substring(url.indexOf(',') + 1))),
    );
  }

  // پروفائل پر لگی DP پہلے، نہ ہو تو Google والی
  Widget _memberDp(String uid, Map<String, dynamic> m) {
    _watchUser(uid);
    final u = _userCache[uid] ?? <String, dynamic>{};
    final saved = '${u['photoUrl'] ?? ''}'.trim();
    final savedName = '${u['name'] ?? ''}'.trim();
    return _roomAvatar(
      saved.isNotEmpty ? saved : '${m['photo'] ?? ''}',
      savedName.isNotEmpty ? savedName : '${m['name'] ?? ''}',
      16,
    );
  }

  /// پاور بٹن: Keep یا Exit
  Future<void> _powerMenu() async {
    Widget button(BuildContext c, IconData icon, String label, String value) =>
        GestureDetector(
          onTap: () => Navigator.pop(c, value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                      colors: [Color(0xFFB36BFF), Color(0xFF5B22B8)]),
                  border: Border.all(color: const Color(0xFFE5C8FF), width: 2),
                ),
                child: Icon(icon, color: Colors.white, size: 38),
              ),
              const SizedBox(height: 10),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.none)),
            ],
          ),
        );

    final choice = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'close',
      barrierColor: const Color(0xD96A1FC2),
      pageBuilder: (c, _, __) => SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 60),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                button(c, Icons.picture_in_picture_alt, 'Keep', 'keep'),
                button(c, Icons.logout, 'Exit', 'exit'),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'exit') {
      Navigator.of(context).pop();
    } else if (choice == 'keep') {
      _keepRoom();
    }
  }

  /// روم پیچھے چلتا رہے اور یوزر باقی ایپ دیکھ سکے
  void _keepRoom() {
    final roomRoute = ModalRoute.of(context);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (c) => Stack(
        children: [
          const HomeScreen(),
          Positioned(
            right: 12,
            bottom: 110,
            child: FloatingActionButton(
              heroTag: null,
              tooltip: 'Back to room',
              backgroundColor: const Color(0xFF7A3FE0),
              onPressed: () =>
                  Navigator.of(c).popUntil((r) => r == roomRoute),
              child: const Icon(Icons.mic, color: Colors.white),
            ),
          ),
        ],
      ),
    ));
  }

  /// روم کی دعوت WhatsApp وغیرہ پر
  Future<void> _shareRoom(String name, String id) async {
    final text = "Join $name's room on RunaPlay! Room ID: $id";
    final encoded = Uri.encodeComponent(text);
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.chat, color: Colors.green),
              title: const Text('WhatsApp'),
              onTap: () =>
                  Navigator.pop(c, 'https://wa.me/?text=$encoded'),
            ),
            ListTile(
              leading: const Icon(Icons.send, color: Colors.blue),
              title: const Text('Telegram'),
              onTap: () => Navigator.pop(
                  c, 'https://t.me/share/url?url=RunaPlay&text=$encoded'),
            ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Copy'),
              onTap: () => Navigator.pop(c, 'copy'),
            ),
          ],
        ),
      ),
    );
    if (choice == null) return;
    if (choice == 'copy') {
      await Clipboard.setData(ClipboardData(text: text));
      _toast('Copied');
      return;
    }
    try {
      final ok = await launchUrl(Uri.parse(choice),
          mode: LaunchMode.externalApplication);
      if (!ok) _toast('Could not open');
    } catch (e) {
      _toast('Could not open: $e');
    }
  }

  Future<void> _openOnline() async {
    final uid = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xF2171027),
      builder: (c) => SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _room.collection('members').snapshots(),
          builder: (context, snap) {
            final docs = snap.data?.docs ?? [];
            return Column(children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Text('Online (${docs.length})',
                    style: const TextStyle(color: Colors.white, fontSize: 16)),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (_, i) => FutureBuilder<
                      DocumentSnapshot<Map<String, dynamic>>>(
                    future: FirebaseFirestore.instance
                        .collection('users')
                        .doc(docs[i].id)
                        .get(),
                    builder: (_, s) {
                      final u = s.data?.data() ?? {};
                      final photo = '${u['photoUrl'] ?? ''}';
                      return ListTile(
                        dense: true,
                        onTap: () => Navigator.pop(c, docs[i].id),
                        leading: CircleAvatar(
                          backgroundImage: photo.startsWith('http')
                              ? NetworkImage(photo)
                              : null,
                          child: photo.startsWith('http')
                              ? null
                              : const Icon(Icons.person),
                        ),
                        title: RainbowText('${u['name'] ?? '...'}',
                            style: const TextStyle(color: Colors.white)),
                        subtitle: RainbowText('ID: ${u['displayId'] ?? '...'}',
                            style: const TextStyle(fontSize: 12)),
                      );
                    },
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    );
    if (uid != null && mounted) _openCard(uid);
  }

  Widget _topBar(Map<String, dynamic> room,
      List<QueryDocumentSnapshot<Map<String, dynamic>>> members) {
    final memberCount = members.length;
    final hu = _userCache[widget.hostId] ?? <String, dynamic>{};
    final savedName = (hu['name'] ?? '').toString().trim();
    final ownerName =
        savedName.isNotEmpty ? savedName : (room['hostName'] ?? 'Host').toString();
    // اوپر روم کا نام دکھائیں؛ نام خالی ہو تو مالک کا
    final title = (room['title'] ?? widget.title).toString().trim();
    final name = title.isNotEmpty ? title : ownerName;
    // روم کی اپنی DP (مالک کی پروفائل DP نہیں)
    final roomDp =
        (room['coverUrl'] ?? room['imageUrl'] ?? '').toString().trim();
    final id = hu['displayId'] != null
        ? hu['displayId'].toString()
        : (widget.roomId.length > 6
            ? widget.roomId.substring(0, 6)
            : widget.roomId);
    // آج روم میں بھیجے گئے گفٹس کے کل کوائنز
    final score =
        _shortCount((room['rank'] as Map?)?['g${periodKeys()[0]}'] ?? 0);

    Widget icon(Widget w, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(left: 14),
          child: GestureDetector(onTap: onTap, child: w),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Column(
        children: [
          Row(
            children: [
              // ہوسٹ کی گلابی گولی
              GestureDetector(
                onTap: () => showRoomInfo(context,
                    hostId: widget.hostId,
                    name: name,
                    roomNumber: id,
                    dp: roomDp,
                    onEdit: _openSettings),
                child: Container(
                padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF6B5A00), Color(0xFF241800)],
                  ),
                  border: Border.all(color: const Color(0xFFB8913E), width: 1.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _roomAvatar(roomDp, name, 22),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: (MediaQuery.of(context).size.width - 252)
                          .clamp(70.0, 108.0)
                          .toDouble(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'ID:$id',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ),
              const Spacer(),
              icon(
                Image.asset('top_stats.png',
                    width: 32,
                    height: 32,
                    errorBuilder: (_, __, ___) => const Icon(Icons.bar_chart_rounded,
                        color: Colors.white, size: 32)),
                () => _toast('Coming soon'),
              ),
              icon(
                Image.asset('top_share.png',
                    width: 32,
                    height: 32,
                    errorBuilder: (_, __, ___) => const Icon(Icons.reply_outlined,
                        color: Colors.white, size: 32)),
                () => _shareRoom(name, id),
              ),
              icon(
                Image.asset('top_power.png',
                    width: 32,
                    height: 32,
                    errorBuilder: (_, __, ___) => const Icon(Icons.power_settings_new_rounded,
                        color: Colors.white, size: 32)),
                _powerMenu,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              // ٹرافی والی گولی
              GestureDetector(
                onTap: () => showContributionRanking(context, _room),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0x66000000),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFFB8913E)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset('trophy.png', width: 24, height: 24),
                      const SizedBox(width: 4),
                      Text(score,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600)),
                      const Icon(Icons.chevron_right,
                          color: Colors.white, size: 24),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              // روم میں موجود لوگوں کی اپنی تازہ DP (تین تک)
              for (final m in members.take(3))
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _memberDp(m.id, m.data()),
                ),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: _openOnline,
                child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0x33000000),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.bar_chart_rounded,
                        color: Colors.white, size: 18),
                    Text('$memberCount',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _seatCell(MicSeat s) {
    final empty = s.isEmpty;
    final sel = !empty && s.userId == _target;
    final av = (s.avatarUrl ?? '').toString();
    final frame = (s.frameUrl ?? '').toString();
    final name = (s.userName ?? '').toString();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _onTapSeat(s),
      onLongPress: () => _onLongPressSeat(s),
      child: LayoutBuilder(
        builder: (context, c) {
          final d = c.maxWidth * 0.56;
          final box = d * 1.3;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: box,
                height: box,
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    if (!empty && s.speaking && !s.muted)
                      IgnorePointer(child: _VoiceWave(size: d)),
                    Container(
                      width: d,
                      height: d,
                      decoration: empty && !s.locked
                          ? null
                          : BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF3A2410),
                              border: Border.all(
                                color: sel
                                    ? const Color(0xFFFFD23F)
                                    : const Color(0xFFD9A24A),
                                width: sel ? 2.5 : 1.5,
                              ),
                            ),
                      child: empty
                          ? (s.locked
                              ? Icon(Icons.lock_rounded,
                                  color: Colors.white70, size: d * 0.45)
                              : Padding(
                                  padding: EdgeInsets.zero,
                                  child: Image.asset(
                                    'mic_seat.png',
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => Icon(
                                        Icons.mic_rounded,
                                        color: _kGold,
                                        size: d * 0.5),
                                  ),
                                ))
                          : ClipOval(
                              child: av.isEmpty
                                  ? Center(
                                      child: Text(
                                        name.isEmpty
                                            ? '?'
                                            : name[0].toUpperCase(),
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800),
                                      ),
                                    )
                                  : Image.network(
                                      av,
                                      width: d,
                                      height: d,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          const SizedBox.shrink(),
                                    ),
                            ),
                    ),
                    if (!empty && frame.isNotEmpty)
                      IgnorePointer(
                        child: Transform.translate(
                          offset: Offset(
                              0, frame.contains('frame_vip9.') ? d * 0.13 : 0),
                          child: Transform.scale(
                            scale: frame.contains('frame_vip9.') ? 1.35 : 1.0,
                            child: Image.network(
                              frame,
                              width: box,
                              height: box,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                    if (s.muted == true)
                      Positioned(
                        right: box * 0.08,
                        bottom: box * 0.08,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.mic_off,
                              size: 12, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      empty ? 'No.${s.number}' : (name.isEmpty ? 'User' : name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: empty ? _kLavender : Colors.white,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              // اس سیشن میں ملنے والے گفٹس کی کل قیمت
              SizedBox(
                height: 16,
                child: !empty && (_seatGifts[s.userId] ?? 0) > 0
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          children: [
                            _coinIcon(13),
                            const SizedBox(width: 3),
                            Text(_shortCount(_seatGifts[s.userId]!),
                                style: const TextStyle(
                                    color: Color(0xFFFFD23F), fontSize: 12)),
                          ],
                        ),
                      )
                    : null,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _seatsGrid(List<MicSeat> seats) {
    Widget row(int from) => Row(
          children: [
            for (var i = from; i < from + 5; i++)
              Expanded(child: _seatCell(seats[i])),
          ],
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 0),
      child: Column(
        children: [
          row(0),
          const SizedBox(height: 16),
          row(5),
        ],
      ),
    );
  }

  Widget _tabsRow() {
    Widget tab(int i, String label) {
      final on = _tab == i;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _tab = i),
        child: Container(
          margin: const EdgeInsets.only(left: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0x44000000),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: on ? const Color(0xFFFFDF8A) : const Color(0x66FFFFFF),
                width: on ? 1.5 : 1),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: on ? FontWeight.w700 : FontWeight.w500,
              color: on ? const Color(0xFFFFEDBB) : Colors.white,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => setState(() => _chatOpen = !_chatOpen),
            child: Icon(
              _chatOpen
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 4),
          tab(0, 'All'),
          tab(2, 'Gifts'),
          tab(1, 'Text'),
        ],
      ),
    );
  }

  /// چیٹ کا ڈبہ: جامنی دھندلا پس منظر
  Widget _msgBox(Widget child) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xAA1A0B02),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x88FFDF8A)),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  /// SVIP چیٹ ببل: کنارے اور عقاب نہیں کھنچتے، صرف بیچ کا حصہ پھیلتا ہے
  Widget _svipBox(Widget child, String url) {
    const s = 3.4;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(
            minWidth: 120,
            minHeight: 60,
            maxWidth: MediaQuery.of(context).size.width * 0.82,
          ),
          padding: const EdgeInsets.fromLTRB(24, 22, 32, 18),
          decoration: BoxDecoration(
            image: DecorationImage(
              image: NetworkImage(url, scale: s),
              centerSlice:
                  const Rect.fromLTRB(110 / s, 95 / s, 210 / s, 120 / s),
              fit: BoxFit.fill,
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _chatList(String announcement) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _msgStream,
      builder: (context, snap) {
        final since = _joinedAt;
        var docs = (snap.data?.docs ?? []).where((d) {
          final at = d.data()['createdAt'] as Timestamp?;
          return d.data()['type'] != 'entry' &&
              since != null &&
              (at == null || at.compareTo(since) >= 0);
        }).toList();
        if (_tab == 1) {
          docs = docs.where((d) => d.data()['type'] != 'gift').toList();
        } else if (_tab == 2) {
          docs = docs.where((d) => d.data()['type'] == 'gift').toList();
        }

        // سب سے اوپر کے مستقل پیغامات (ویلکم + اعلان)
        final heads = <Widget>[
          if (_tab == 0)
            _msgBox(Text(
              announcement,
              style: const TextStyle(color: Color(0xFFFFF08A), fontSize: 16),
            )),
        ];

        return ListView.builder(
          reverse: true,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          itemCount: docs.length + heads.length,
          itemBuilder: (context, i) {
            // لسٹ الٹی ہے، اس لیے آخری انڈیکس سب سے اوپر ہے
            if (i >= docs.length) {
              return heads[heads.length - 1 - (i - docs.length)];
            }
            final m = docs[i].data();
            final isGift = m['type'] == 'gift';
            final uid = (m['uid'] ?? '').toString();
            if (uid.isNotEmpty) _watchUser(uid);

            if (m['type'] == 'luckybag') {
              return LuckyBagCard(
                  key: ValueKey(docs[i].id), bag: docs[i].reference, data: m);
            }

            Widget tappable(Widget child) => GestureDetector(
                  onTap: uid.isEmpty ? null : () => _openCard(uid),
                  child: child,
                );

            if (isGift) {
              return tappable(_msgBox(Text(
                '${m['name']}: ${m['text']}',
                style: const TextStyle(
                    color: Color(0xFFFFD23F),
                    fontWeight: FontWeight.bold,
                    fontSize: 15),
              )));
            }

            final bubble = equippedImage(_userCache[uid], 'chat_bubble');
            Widget box(Widget child) =>
                bubble == null ? _msgBox(child) : _svipBox(child, bubble);

            final special = isSpecialId(_userCache[uid]?['displayId']);
            if (special) {
              return tappable(box(Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: RainbowText('${m['name']}', enabled: true),
                  ),
                  Flexible(
                    child: Text(
                      ': ${m['text']}',
                      style:
                          const TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ],
              )));
            }
            return tappable(box(Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${m['name']}',
                    style: const TextStyle(color: _kPink),
                  ),
                  TextSpan(
                    text: ': ${m['text']}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ],
              ),
              style: const TextStyle(fontSize: 16),
            )));
          },
        );
      },
    );
  }

  /// تصویر والا بٹن (PNG نہ ملے تو پرانا آئیکن والا بٹن دکھتا ہے)
  Widget _imgBtn(
    String asset,
    double size,
    VoidCallback onTap, {
    required IconData icon,
    double opacity = 1,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: opacity,
        child: Image.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, __, ___) => _bubble(
            size: size,
            child: Icon(icon, color: _kGold, size: size * 0.5),
          ),
        ),
      ),
    );
  }

  Widget _bottomBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: GestureDetector(
            onTap: _openChatInput,
            child: Container(
              margin: const EdgeInsets.only(right: 4),
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0x88201004),
                borderRadius: BorderRadius.circular(21),
                border: Border.all(color: const Color(0xFFB8913E)),
              ),
              child: const Text('Chat',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ),
          ),
          _imgBtn('btn_emoji.png', 42, () => _toast('Emoji coming soon'),
              icon: Icons.sentiment_satisfied_alt_rounded),
          _imgBtn('btn_speaker.png', 42, _toggleSpeaker,
              icon: Icons.volume_up_rounded,
              opacity: _speakerOff ? 0.45 : 1),
          _imgBtn('btn_mail.png', 42, () => _toast('Messages coming soon'),
              icon: Icons.mail_rounded),
          _imgBtn('btn_apps.png', 42, _openTools, icon: Icons.apps_rounded),
          _imgBtn('btn_mic.png', 42,
              () => _onMic ? _toggleMute() : _toast('Tap a seat to join the mic'),
              icon: Icons.mic_rounded,
              opacity: (_onMic && _muted) ? 0.45 : 1),
          _imgBtn(
            'btn_gift.png',
            42,
            () async {
              final snap =
                  await _room.collection('members').doc(_target).get();
              final name = (snap.data()?['name'] ??
                      (_target == widget.hostId ? 'Host' : 'User'))
                  .toString();
              await _openGifts(name);
            },
            icon: Icons.card_giftcard_rounded,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: const Color(0xFF3A1A04),
      body: Stack(
        children: [
          const Positioned.fill(child: _RoomBackground()),
          SafeArea(
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: _roomStream,
              builder: (context, roomSnap) {
                final room = roomSnap.data?.data() ?? <String, dynamic>{};
                final locked = ((room['lockedSeats'] ?? const []) as List)
                    .map((e) => (e as num).toInt())
                    .toSet();
                final mutedSeats = ((room['mutedSeats'] ?? const []) as List)
                    .map((e) => (e as num).toInt())
                    .toSet();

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
                    for (final n in mutedSeats) {
                      if (n >= 1 && n <= kSeatCount) {
                        seats[n - 1].muted = true;
                      }
                    }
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
                        final savedName = ((u['name'] ?? '') as String).trim();
                        final photo = savedPhoto.isNotEmpty
                            ? savedPhoto
                            : (m['photo'] ?? '') as String;

                        seat.userId = d.id;
                        _seatGifts[d.id] =
                            (m['giftTotal'] as num?)?.toInt() ?? 0;
                        seat.userName = savedName.isNotEmpty
                            ? savedName
                            : (m['name'] ?? '') as String;
                        seat.avatarUrl = photo.isEmpty ? null : photo;
                        seat.frameUrl = RoomEffects.on(RoomEffects.frame)
                            ? frameUrlFrom(u)
                            : null;
                        seat.displayId = u['displayId'];
                        seat.muted = m['muted'] == true;
                        seat.speaking = m['speaking'] == true;
                      }
                    }

                    return Stack(
                      children: [
                        Column(
                          children: [
                            _topBar(room, docs),
                            if (_status != null)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade900,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(_status!,
                                    style: const TextStyle(color: Colors.white)),
                              ),
                            _seatsGrid(seats),
                            _tabsRow(),
                            Expanded(
                              child: _chatOpen
                                  ? _chatList(announcementOf(_profile))
                                  : const SizedBox.shrink(),
                            ),
                            _bottomBar(),
                          ],
                        ),
                        if (_entry != null)
                          Positioned(left: 8, right: 8, top: 300, child: _entryStrip(_entry!)),
                        // دائیں طرف تیرتے بٹن
                        Positioned(
                          right: 8,
                          bottom: 150,
                          child: _imgBtn(
                            'fab_rocket.png',
                            56,
                            () => _toast('Coming soon'),
                            icon: Icons.rocket_launch_rounded,
                          ),
                        ),
                        Positioned(
                          right: 8,
                          bottom: 82,
                          child: _imgBtn(
                            'fab_game.png',
                            56,
                            () => showGamePanel(context),
                            icon: Icons.sports_esports_rounded,
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// بھورا سنہری پس منظر
class _RoomBackground extends StatelessWidget {
  const _RoomBackground();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF9A5A14), Color(0xFF4A2204), Color(0xFF1A0802)],
        ),
      ),
    );
  }
}

class _VoiceWave extends StatefulWidget {
  final double size;
  const _VoiceWave({required this.size});
  @override
  State<_VoiceWave> createState() => _VoiceWaveState();
}

class _VoiceWaveState extends State<_VoiceWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            for (final t in [_c.value, (_c.value + 0.5) % 1])
              Transform.scale(
                scale: 1 + 0.45 * t,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: const Color(0xFFFFD15A).withOpacity(1 - t),
                        width: 2.5),
                  ),
                ),
              ),
          ],
        ),
      );
}
