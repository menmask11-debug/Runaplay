// "Room tools" menu: ویڈیو والے ڈیزائن کی طرح 4 کالم کا گرڈ۔
// showRoomTools() دبائے گئے ٹول کی key واپس دیتا ہے (مثلاً 'lock')،
// اور شیٹ بند ہو جاتی ہے۔ Noise reduction سوئچ شیٹ بند نہیں کرتا۔
import 'package:flutter/material.dart';

const _soft = Color(0xFFFAEED9);
const _bubble = Color(0xFFF3DDB0);
const _label = Color(0xFF5A3B0C);
const _gold = Color(0xFF9B6B19);

class _Tool {
  final String key;
  final String label;
  final IconData? icon;
  final Color? color;
  final bool hostOnly;
  const _Tool(this.key, this.label,
      {this.icon, this.color, this.hostOnly = false});
}

const List<_Tool> _tools = [
  _Tool('youtube', 'YouTube', icon: Icons.play_circle_fill, color: Colors.red),
  _Tool('luckybag', 'Lucky Bag', icon: Icons.redeem, color: Color(0xFFD9382B)),
  _Tool('winner', 'Supper Winner',
      icon: Icons.casino, color: Color(0xFF6B3FA0)),
  _Tool('music', 'Music', icon: Icons.music_note, color: _gold),
  _Tool('pk', 'PK'),
  _Tool('store', 'Store', icon: Icons.storefront, color: _gold),
  _Tool('setting', 'Setting',
      icon: Icons.settings, color: _gold, hostOnly: true),
  _Tool('clear', 'Clear Message',
      icon: Icons.delete_outline, color: _gold, hostOnly: true),
  _Tool('lock', 'Lock', icon: Icons.lock_outline, color: _gold, hostOnly: true),
  _Tool('theme', 'Theme', icon: Icons.palette_outlined, color: _gold),
  _Tool('mic', 'Mic Setting',
      icon: Icons.mic_none, color: _gold, hostOnly: true),
  _Tool('effects', 'Effects', icon: Icons.auto_awesome, color: _gold),
];

Future<String?> showRoomTools(
  BuildContext context, {
  required bool isHost,
  required bool noiseOn,
  required ValueChanged<bool> onNoiseChanged,
}) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _RoomToolsSheet(
      isHost: isHost,
      noiseOn: noiseOn,
      onNoiseChanged: onNoiseChanged,
    ),
  );
}

class _RoomToolsSheet extends StatefulWidget {
  final bool isHost;
  final bool noiseOn;
  final ValueChanged<bool> onNoiseChanged;
  const _RoomToolsSheet({
    required this.isHost,
    required this.noiseOn,
    required this.onNoiseChanged,
  });

  @override
  State<_RoomToolsSheet> createState() => _RoomToolsSheetState();
}

class _RoomToolsSheetState extends State<_RoomToolsSheet> {
  late bool _noise = widget.noiseOn;

  void _toggleNoise([bool? v]) {
    setState(() => _noise = v ?? !_noise);
    widget.onNoiseChanged(_noise);
  }

  Widget _tile({
    required Widget icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          SizedBox(width: 52, height: 52, child: Center(child: icon)),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: _label),
          ),
        ],
      ),
    );
  }

  /// PNG آئیکن؛ تصویر نہ ملے تو fallback آئیکن گول دائرے میں دکھتا ہے۔
  Widget _png(String name, Widget fallback) {
    return Image.asset(
      name,
      width: 52,
      height: 52,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => _circle(fallback),
    );
  }

  Widget _circle(Widget child) {
    return Container(
      width: 48,
      height: 48,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: _bubble),
      alignment: Alignment.center,
      child: child,
    );
  }

  Widget _iconFor(_Tool t) {
    final Widget fallback = t.key == 'pk'
        ? const Text('PK',
            style: TextStyle(
                color: Color(0xFFD9382B),
                fontWeight: FontWeight.w900,
                fontStyle: FontStyle.italic,
                fontSize: 17))
        : Icon(t.icon, color: t.color, size: 24);
    // Supper Winner کی ابھی کوئی PNG نہیں ہے
    if (t.key == 'winner') return _circle(fallback);
    return _png('rt_${t.key}.png', fallback);
  }

  @override
  Widget build(BuildContext context) {
    final items =
        _tools.where((t) => widget.isHost || !t.hostOnly).toList();

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_soft, Colors.white],
          stops: [0, 0.3],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Room tools',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87)),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 14,
                childAspectRatio: 0.85,
                children: [
                  for (final t in items)
                    _tile(
                      icon: _iconFor(t),
                      label: t.label,
                      onTap: () => Navigator.pop(context, t.key),
                    ),
                  _tile(
                    // بند ہو تو آئیکن ہلکا، آن ہو تو پورا رنگ اور سبز نشان
                    icon: Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: _noise ? 1 : 0.45,
                          child: _png(
                              'rt_noise.png',
                              const Icon(Icons.graphic_eq,
                                  color: _gold, size: 24)),
                        ),
                        if (_noise)
                          const Positioned(
                            top: 0,
                            right: 0,
                            child: Icon(Icons.check_circle,
                                color: Colors.green, size: 16),
                          ),
                      ],
                    ),
                    label: 'Noise reduction',
                    onTap: _toggleNoise,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
