// "Effects" شیٹ: روم کے اثرات آن / آف۔ انتخاب فون میں محفوظ رہتا ہے۔
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _ink = Color(0xFF45294F);

class RoomEffects {
  static const gift = 'gift';
  static const frame = 'frame';
  static const entry = 'entry';
  static const giftBanner = 'giftBanner';
  static const envelopeBanner = 'envelopeBanner';
  static const gameBanner = 'gameBanner';

  static const labels = {
    gift: 'Gift effects',
    frame: 'Frame effects',
    entry: 'Entry effects',
    giftBanner: 'Gift banner notification',
    envelopeBanner: 'Red envelope banner notification',
    gameBanner: 'Game banner notification',
  };

  static final Map<String, bool> _values = {};

  static bool on(String key) => _values[key] ?? true;

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    for (final k in labels.keys) {
      _values[k] = p.getBool('fx_$k') ?? true;
    }
  }

  static Future<void> set(String key, bool value) async {
    _values[key] = value;
    final p = await SharedPreferences.getInstance();
    await p.setBool('fx_$key', value);
  }
}

Future<void> showEffectsSheet(
  BuildContext context, {
  required VoidCallback onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _EffectsSheet(onChanged: onChanged),
  );
}

class _EffectsSheet extends StatefulWidget {
  final VoidCallback onChanged;
  const _EffectsSheet({required this.onChanged});

  @override
  State<_EffectsSheet> createState() => _EffectsSheetState();
}

class _EffectsSheetState extends State<_EffectsSheet> {
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Effects',
                style: TextStyle(
                    color: _ink, fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            for (final e in RoomEffects.labels.entries)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(e.value,
                    style: const TextStyle(color: _ink, fontSize: 14)),
                value: RoomEffects.on(e.key),
                activeColor: const Color(0xFFFFD58A),
                activeTrackColor: const Color(0xFFB026D9),
                onChanged: (v) {
                  setState(() => RoomEffects.set(e.key, v));
                  widget.onChanged();
                },
              ),
          ],
        ),
      ),
    );
  }
}
