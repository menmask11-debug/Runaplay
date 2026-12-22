import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// روم کی سیٹنگز۔ room.dart اسی کلاس کو استعمال کرتی ہے۔
class RoomSettings {
  String name;
  String announcement;
  int memberFee;
  String micPermission;
  String? coverUrl;
  String? coverPath;
  bool adminsManageSeats;

  RoomSettings({
    required this.name,
    this.announcement = '',
    this.memberFee = 0,
    this.micPermission = 'All',
    this.coverUrl,
    this.coverPath,
    this.adminsManageSeats = false,
  });
}

const Color _kCard = Color(0xFFFFCBF8);
const Color _kInk = Color(0xFF2A1B3D);
const Color _kMuted = Color(0xFF8E7A9B);
const Color _kArrow = Color(0xFFB9A3C7);
const Color _kLine = Color(0x33FFFFFF);

class RoomSettingPage extends StatefulWidget {
  final RoomSettings settings;
  final Future<void> Function(RoomSettings) onChanged;

  const RoomSettingPage({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  @override
  State<RoomSettingPage> createState() => _RoomSettingPageState();
}

class _RoomSettingPageState extends State<RoomSettingPage> {
  final _picker = ImagePicker();

  RoomSettings get s => widget.settings;

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _save() async {
    try {
      await widget.onChanged(s);
    } catch (e) {
      _toast('Could not save: $e');
    }
    if (mounted) setState(() {});
  }

  Future<void> _pickCover() async {
    try {
      final x = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        imageQuality: 70,
      );
      if (x == null) return;
      setState(() => s.coverPath = x.path);
      await _save();
    } catch (e) {
      _toast('Could not pick image: $e');
    }
  }

  Future<String?> _askText(
    String title,
    String initial, {
    int? maxLength,
    TextInputType? type,
    int maxLines = 1,
  }) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: maxLength,
          keyboardType: type,
          minLines: 1,
          maxLines: maxLines,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _editName() async {
    final v = await _askText('Room Name', s.name, maxLength: 30);
    if (v == null || v.isEmpty) return;
    setState(() => s.name = v);
    await _save();
  }

  Future<void> _editAnnouncement() async {
    final v = await _askText('Announcement', s.announcement,
        maxLength: 200, maxLines: 4);
    if (v == null) return;
    setState(() => s.announcement = v);
    await _save();
  }

  Future<void> _editFee() async {
    final v = await _askText('Member Fee', '${s.memberFee}',
        maxLength: 9, type: TextInputType.number);
    if (v == null) return;
    final n = int.tryParse(v);
    if (n == null || n < 0) {
      _toast('Enter a valid number');
      return;
    }
    setState(() => s.memberFee = n);
    await _save();
  }

  Future<void> _pickMic() async {
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final o in const ['All', 'Host only'])
              ListTile(
                title: Text(o),
                trailing:
                    o == s.micPermission ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(c, o),
              ),
          ],
        ),
      ),
    );
    if (v == null) return;
    setState(() => s.micPermission = v);
    await _save();
  }

  // ---------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------

  Widget _cover() {
    Widget img;
    if (s.coverPath != null) {
      img = Image.file(File(s.coverPath!), fit: BoxFit.cover);
    } else if ((s.coverUrl ?? '').isNotEmpty) {
      final u = s.coverUrl!;
      img = Image(
        image: u.startsWith('data:')
            ? MemoryImage(base64Decode(u.substring(u.indexOf(',') + 1)))
            : NetworkImage(u) as ImageProvider,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const _CoverPlaceholder(),
      );
    } else {
      img = const _CoverPlaceholder();
    }
    return GestureDetector(
      onTap: _pickCover,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(width: 130, height: 130, child: img),
      ),
    );
  }

  Widget _arrow() =>
      const Icon(Icons.chevron_right_rounded, color: _kArrow, size: 26);

  Widget _valueText(String t) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 150),
        child: Text(
          t,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: _kMuted, fontSize: 16),
        ),
      );

  Widget _row(
    String label, {
    Widget? value,
    VoidCallback? onTap,
    Widget? trailing,
    bool last = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 19),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: _kLine, width: 1)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: _kInk,
                  fontSize: 17,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (value != null) ...[value, const SizedBox(width: 6)],
            trailing ?? _arrow(),
          ],
        ),
      ),
    );
  }

  Widget _card(List<Widget> rows) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(children: rows),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF241F78),
              Color(0xFF4B2A8A),
              Color(0xFFA45EA8),
              Color(0xFFE6DDEE),
              Color(0xFFFFFFFF),
            ],
            stops: [0.0, 0.25, 0.5, 0.78, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // اوپر کی بار: واپس تیر + عنوان
              SizedBox(
                height: 56,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Text(
                      'Room Setting',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: Colors.white, size: 24),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: Text(
                        'Room Cover',
                        style: TextStyle(
                          color: Color(0xFF1A1030),
                          fontSize: 17,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Center(child: _cover()),
                    const SizedBox(height: 24),
                    _card([
                      _row(
                        'Room Name',
                        value: _valueText(s.name),
                        onTap: _editName,
                      ),
                      _row(
                        'Announcement',
                        value: _valueText(s.announcement),
                        onTap: _editAnnouncement,
                      ),
                      _row(
                        'Member Fee',
                        value: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              'coin.png',
                              width: 20,
                              height: 20,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(width: 6),
                            _valueText('${s.memberFee}'),
                          ],
                        ),
                        onTap: _editFee,
                        last: true,
                      ),
                    ]),
                    _card([
                      _row(
                        'Room Blacklist',
                        onTap: () => _toast('Coming soon'),
                      ),
                      _row(
                        'Guests Setting',
                        onTap: () => _toast('Coming soon'),
                      ),
                      _row(
                        'Mic Permission',
                        value: _valueText(s.micPermission),
                        onTap: _pickMic,
                      ),
                      _row(
                        'Admins manage seats',
                        trailing: Switch(
                          value: s.adminsManageSeats,
                          onChanged: (v) {
                            setState(() => s.adminsManageSeats = v);
                            _save();
                          },
                          activeColor: Colors.white,
                          activeTrackColor: const Color(0xFFE81CFF),
                          inactiveThumbColor: Colors.white,
                          inactiveTrackColor: const Color(0xFFC9C3CF),
                          trackOutlineColor:
                              WidgetStateProperty.all(Colors.transparent),
                        ),
                        last: true,
                      ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0x55FFFFFF),
      alignment: Alignment.center,
      child: const Icon(Icons.add_photo_alternate_rounded,
          color: Colors.white, size: 44),
    );
  }
}
