// Room Setting screen, modelled on the reference video.
// Add to pubspec.yaml:  image_picker: ^1.0.7
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class RoomSettings {
  String name;
  String announcement;
  int memberFee;
  String micPermission; // "All" or "Host only"
  String? coverPath; // local file just picked
  String? coverUrl; // already uploaded cover

  RoomSettings({
    required this.name,
    required this.announcement,
    this.memberFee = 0,
    this.micPermission = 'All',
    this.coverPath,
    this.coverUrl,
  });
}

const _purple = Color(0xFF9B6B19);
const _purpleSoft = Color(0xFFFAEED9);

class RoomSettingPage extends StatefulWidget {
  final RoomSettings settings;
  final ValueChanged<RoomSettings>? onChanged; // call your API here
  final VoidCallback? onOpenBlacklist;
  final VoidCallback? onOpenGuests;

  const RoomSettingPage({
    super.key,
    required this.settings,
    this.onChanged,
    this.onOpenBlacklist,
    this.onOpenGuests,
  });

  @override
  State<RoomSettingPage> createState() => _RoomSettingPageState();
}

class _RoomSettingPageState extends State<RoomSettingPage> {
  late final RoomSettings s = widget.settings;
  final _picker = ImagePicker();

  void _save() {
    setState(() {});
    widget.onChanged?.call(s);
  }

  Future<void> _pickCover() async {
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      s.coverPath = file.path;
      _save();
    }
  }

  Future<void> _editText(String title, String current, ValueChanged<String> done,
      {TextInputType type = TextInputType.text, int maxLines = 1}) async {
    final c = TextEditingController(text: current);
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          keyboardType: type,
          maxLines: maxLines,
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      done(result);
      _save();
    }
  }

  Future<void> _pickMic() async {
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: ['All', 'Host only']
              .map((o) => ListTile(
                    title: Text(o),
                    trailing: o == s.micPermission ? const Icon(Icons.check, color: _purple) : null,
                    onTap: () => Navigator.pop(context, o),
                  ))
              .toList(),
        ),
      ),
    );
    if (v != null) {
      s.micPermission = v;
      _save();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.light().copyWith(
        colorScheme: ColorScheme.fromSeed(seedColor: _purple),
      ),
      child: Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_purpleSoft, Colors.white],
            stops: [0, 0.35],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _topBar(context),
              const SizedBox(height: 16),
              _cover(),
              const SizedBox(height: 20),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    _row('Room Name', s.name,
                        () => _editText('Room Name', s.name, (v) => s.name = v)),
                    _row('Announcement', s.announcement,
                        () => _editText('Announcement', s.announcement, (v) => s.announcement = v, maxLines: 4)),
                    _row('Member Fee', '${s.memberFee}',
                        () => _editText('Member Fee', '${s.memberFee}',
                            (v) => s.memberFee = int.tryParse(v) ?? s.memberFee,
                            type: TextInputType.number),
                        leading: const Icon(Icons.monetization_on, color: Colors.amber, size: 18)),
                    _row('Room Blacklist', '', widget.onOpenBlacklist),
                    _row('Guests Setting', '', widget.onOpenGuests),
                    _row('Mic Permission', s.micPermission, _pickMic, last: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _topBar(BuildContext context) => SizedBox(
        height: 48,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                onPressed: () => Navigator.maybePop(context),
              ),
            ),
            const Text('Room Setting',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Widget _cover() => Column(
        children: [
          GestureDetector(
            onTap: _pickCover,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: 84,
                height: 84,
                color: _purple,
                alignment: Alignment.center,
                child: s.coverPath != null
                    ? Image.file(File(s.coverPath!), width: 84, height: 84, fit: BoxFit.cover)
                    : s.coverUrl != null
                        ? Image.network(s.coverUrl!, width: 84, height: 84, fit: BoxFit.cover)
                        : Text(
                        s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
                        style: const TextStyle(color: Colors.white, fontSize: 36),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text('Room Cover', style: TextStyle(fontSize: 13, color: Colors.black54)),
        ],
      );

  Widget _row(String label, String value, VoidCallback? onTap,
      {Widget? leading, bool last = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFF0F0F0))),
        ),
        child: Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 16),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (leading != null) ...[leading, const SizedBox(width: 4)],
                  Flexible(
                    child: Text(
                      value,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Colors.black54),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 20, color: Colors.black38),
          ],
        ),
      ),
    );
  }
}
