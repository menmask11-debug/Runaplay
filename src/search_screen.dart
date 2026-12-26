import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'room.dart';
import 'user_id.dart';
import 'user_profile_view.dart';

const _field = Color(0xFF024502);
const _line = Color(0xFF6BF04A);
const _light = Color(0xFFA9F78A);

const _flags = {
  'Pakistan': '🇵🇰', 'India': '🇮🇳', 'Bangladesh': '🇧🇩', 'Nepal': '🇳🇵',
  'Philippines': '🇵🇭', 'Myanmar': '🇲🇲', 'Saudi Arabia': '🇸🇦',
  'United Arab Emirates': '🇦🇪', 'Indonesia': '🇮🇩', 'Qatar': '🇶🇦',
  'Kuwait': '🇰🇼', 'Oman': '🇴🇲', 'Sri Lanka': '🇱🇰', 'Malaysia': '🇲🇾',
  'Afghanistan': '🇦🇫', 'Egypt': '🇪🇬', 'Turkey': '🇹🇷',
};

ImageProvider? _image(String v) {
  if (v.isEmpty) return null;
  try {
    return v.startsWith('data:')
        ? MemoryImage(base64Decode(v.substring(v.indexOf(',') + 1)))
        : NetworkImage(v) as ImageProvider;
  } catch (_) {
    return null;
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _key = 'recent_searches';
  final _text = TextEditingController();
  Timer? _wait;
  bool _rooms = true;
  bool _loading = false;
  String? _error;
  List<String> _recent = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _users = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _found = [];
  int _run = 0;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _recent = p.getStringList(_key) ?? []);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _saveRecent() async =>
      (await SharedPreferences.getInstance()).setStringList(_key, _recent);

  void _remember() {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    setState(() => _recent = [t, ..._recent.where((e) => e != t)].take(10).toList());
    _saveRecent();
  }

  void _changed(String _) {
    _wait?.cancel();
    setState(() => _loading = _text.text.trim().isNotEmpty);
    _wait = Timer(const Duration(milliseconds: 500), _search);
  }

  /// ID se user dhoondta hai, phir usi user ka room.
  Future<void> _search() async {
    final t = _text.text.trim();
    final run = ++_run;
    if (t.isEmpty) return;
    try {
      final db = FirebaseFirestore.instance;
      final col = db.collection('users');
      var q = await col.where('displayId', isEqualTo: idValue(t)).get();
      if (q.docs.isEmpty) {
        q = await col.where('displayId', isEqualTo: t).get();
      }
      final rooms = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
      for (final u in q.docs.take(5)) {
        final r = await db
            .collection('rooms')
            .where('hostId', isEqualTo: u.id)
            .get();
        rooms.addAll(r.docs);
      }
      if (!mounted || run != _run) return;
      setState(() {
        _users = q.docs;
        _found = rooms;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || run != _run) return;
      setState(() {
        _error = 'Search failed: $e';
        _loading = false;
      });
    }
  }

  Widget _tabButton(String label, bool rooms) {
    final on = _rooms == rooms;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _rooms = rooms),
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? null : _field,
            gradient: on
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFD9FFC4), Color(0xFF57F52E)])
                : null,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? _light : _line, width: 1.5),
          ),
          child: Text(label,
              style: TextStyle(
                  color: on ? _field : Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final idle = _text.text.trim().isEmpty;
    return Scaffold(
      backgroundColor: idle ? const Color(0xFF024502) : const Color(0xFF98FA80),
      body: Column(children: [
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: idle
                  ? const [
                      Color(0xFF015201),
                      Color(0xFF38BE25),
                      Color(0xFF017301)
                    ]
                  : const [
                      Color(0xFF015201),
                      Color(0xFF3BE822),
                      Color(0xFF98FA80)
                    ],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 26),
              child: Column(children: [
                const Stack(alignment: Alignment.center, children: [
                  Align(
                      alignment: Alignment.centerLeft,
                      child: BackButton(color: Colors.white)),
                  Text('Search',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 8),
                TextField(
                  controller: _text,
                  onChanged: _changed,
                  onSubmitted: (_) {
                    _remember();
                    _search();
                  },
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: _field,
                    hintText: 'Search room or member ID',
                    hintStyle: const TextStyle(color: _light),
                    prefixIcon: const Icon(Icons.search, color: Colors.white),
                    suffixIcon: idle
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () {
                              _text.clear();
                              _changed('');
                            }),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: const BorderSide(color: _line, width: 1.5)),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: const BorderSide(color: _line, width: 2)),
                  ),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  _tabButton('Rooms', true),
                  const SizedBox(width: 10),
                  _tabButton('Users', false),
                ]),
              ]),
            ),
          ),
        ),
        Expanded(child: idle ? _recentList() : _results()),
      ]),
    );
  }

  Widget _recentList() => ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        children: [
          Row(children: [
            const Expanded(
              child: Text('Recent searches',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w700)),
            ),
            TextButton(
              onPressed: () {
                setState(() => _recent = []);
                _saveRecent();
              },
              child: const Text('Clear', style: TextStyle(color: _light)),
            ),
          ]),
          for (final r in _recent)
            ListTile(
              leading: const Icon(Icons.history, color: _light),
              title: Text(r, style: const TextStyle(color: Colors.white)),
              onTap: () {
                _text.text = r;
                _changed(r);
              },
            ),
        ],
      );

  Widget _note(String t) => Center(
      child: Text(t,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _field, fontSize: 16)));

  Widget _results() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _field));
    }
    if (_error != null) return _note(_error!);
    if (!_rooms) {
      if (_users.isEmpty) return _note('No user found');
      return ListView(padding: const EdgeInsets.all(12), children: [
        for (final u in _users) _userTile(u),
      ]);
    }
    if (_found.isEmpty) return _note('No room found');
    return GridView.count(
      padding: const EdgeInsets.all(16),
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: .9,
      children: [for (final r in _found) _roomCard(r)],
    );
  }

  Widget _userTile(QueryDocumentSnapshot<Map<String, dynamic>> u) {
    final d = u.data();
    final photo = _image('${d['photoUrl'] ?? ''}');
    return Card(
      color: _field,
      child: ListTile(
        contentPadding: const EdgeInsets.all(8),
        leading: CircleAvatar(
            radius: 28,
            backgroundImage: photo,
            child: photo == null ? const Icon(Icons.person) : null),
        title: Text('${d['name'] ?? 'User'}',
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w800)),
        trailing: Text('ID:${d['displayId'] ?? ''}',
            style: const TextStyle(color: Colors.white, fontSize: 15)),
        onTap: () {
          _remember();
          Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => UserFullProfilePage(uid: u.id)));
        },
      ),
    );
  }

  Widget _roomCard(QueryDocumentSnapshot<Map<String, dynamic>> r) {
    final d = r.data();
    final title = '${d['title'] ?? 'Room'}';
    final host = '${d['hostId'] ?? ''}';
    final cover = _image('${d['imageUrl'] ?? ''}');
    final id = _users.where((u) => u.id == host).firstOrNull?.data()['displayId'];
    return GestureDetector(
      onTap: () {
        _remember();
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) =>
                RoomScreen(roomId: r.id, title: title, hostId: host)));
      },
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFFE6FCCB),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF22A012), width: 2),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              if (cover != null)
                Image(image: cover, fit: BoxFit.cover)
              else
                const Icon(Icons.mic, size: 56, color: Color(0xFF22A012)),
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: _field, borderRadius: BorderRadius.circular(12)),
                  child: Text('📊 ${d['listeners'] ?? 0}',
                      style:
                          const TextStyle(color: Colors.white, fontSize: 12)),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$title ${_flags[d['country']] ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: _field,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
              Text('ID: ${id ?? ''}', style: const TextStyle(color: _field)),
            ]),
          ),
        ]),
      ),
    );
  }
}
