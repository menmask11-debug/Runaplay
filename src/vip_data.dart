import 'package:flutter/material.dart';

/// ایک privilege (مثلاً Badge, Frame)
class VipPrivilege {
  final String label;
  final IconData icon;
  const VipPrivilege(this.label, this.icon);
}

/// ایک VIP / SVIP لیول
class VipTier {
  final int level;
  final String name;
  final Color accent; // مرکزی رنگ
  final Color dark; // پس منظر کا گہرا رنگ
  final String dailyReward; // TODO: اپنی اصل Daily Reward یہاں لکھیں
  final String price; // TODO: اپنی اصل قیمت یہاں لکھیں
  final List<VipPrivilege> privileges;

  const VipTier({
    required this.level,
    required this.name,
    required this.accent,
    required this.dark,
    required this.dailyReward,
    required this.price,
    required this.privileges,
  });
}

const _vipPrivileges = [
  VipPrivilege('Daily Reward', Icons.monetization_on),
  VipPrivilege('Badge', Icons.shield),
  VipPrivilege('Frame', Icons.crop_square),
  VipPrivilege('Colored Username', Icons.text_fields),
  VipPrivilege('Profile Card Style', Icons.badge),
  VipPrivilege('Entry', Icons.login),
];

const _svipPrivileges = [
  VipPrivilege('Daily Reward', Icons.monetization_on),
  VipPrivilege('Special Room Welcome', Icons.meeting_room),
  VipPrivilege('Special Medal', Icons.military_tech),
  VipPrivilege('Special Icon', Icons.stars),
  VipPrivilege('Exclusive Frame', Icons.filter_frames),
  VipPrivilege('Exclusive Mounts', Icons.rocket_launch),
  VipPrivilege('Personal Decoration', Icons.auto_awesome),
  VipPrivilege('Room Frame', Icons.crop_portrait),
  VipPrivilege('Photo Album Decoration', Icons.photo_album),
];

const _accents = [
  Color(0xFFE0A066), Color(0xFFC5D2DE), Color(0xFF3DDC97), Color(0xFF5CCBFF),
  Color(0xFFFFD34E), Color(0xFFFF6B7A), Color(0xFFC690FF), Color(0xFF6F95FF),
  Color(0xFFFFA14D), Color(0xFFFFF1B8),
];

const _darks = [
  Color(0xFF3A2210), Color(0xFF2D3A47), Color(0xFF0A3D2A), Color(0xFF0E3A5C),
  Color(0xFF5C3D08), Color(0xFF5C0F1B), Color(0xFF3A1670), Color(0xFF13236B),
  Color(0xFF6B1F08), Color(0xFF8A6410),
];

List<VipTier> _build(List<String> names, List<VipPrivilege> privileges) {
  return List.generate(10, (i) {
    return VipTier(
      level: i + 1,
      name: names[i],
      accent: _accents[i],
      dark: _darks[i],
      dailyReward: '0', // TODO
      price: '0', // TODO
      privileges: privileges,
    );
  });
}

final List<VipTier> vipTiers = _build(const [
  'Novice Voyager', 'Silver Knight', 'Jade Guardian', 'Frost Warden',
  'Golden Sentinel', 'Crimson Lord', 'Amethyst Regent', 'Sapphire Sovereign',
  'Phoenix Emperor', 'Astral Crownkeeper',
], _vipPrivileges);

final List<VipTier> svipTiers = _build(const [
  'Rising Noble', 'Rose Duchess', 'Jade Archduke', 'Frost Prince',
  'Golden Monarch', 'Ruby Sovereign', 'Violet Emperor', 'Azure Overlord',
  'Solar Phoenix', 'Celestial Throne',
], _svipPrivileges);
