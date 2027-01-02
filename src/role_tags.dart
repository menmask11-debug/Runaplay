import 'package:flutter/material.dart';

const _roleTags = [
  ('isManager', 'tag_manager.png'),
  ('isSuperAdmin', 'tag_super_admin.png'),
  ('isStaffAdmin', 'tag_admin.png'),
  ('isBdLeader', 'tag_bd_leader.png'),
  ('isBd', 'tag_bd.png'),
  ('isAgency', 'tag_agency.png'),
  ('isHost', 'tag_host.png'),
  ('isCsLeader', 'tag_cs_leader.png'),
  ('isCs', 'tag_cs.png'),
  ('isAssistant', 'tag_assistant.png'),
  ('isCoinSeller', 'tag_coin_seller.png'),
  ('isSuperSeller', 'tag_super_seller.png'),
];

List<Widget> roleTags(Map<String, dynamic> d) => [
      for (final (flag, image) in _roleTags)
        if (d[flag] == true || (flag == 'isBd' && d['isBD'] == true))
          Image.asset(image, height: 24),
    ];

// ہر رول کا بیج رول ہٹے تو بیج بھی خود ہٹ جاتا ہے
List<String> roleBadges(Map<String, dynamic> d) => [
      for (final (flag, image) in _roleTags)
        if (d[flag] == true || (flag == 'isBd' && d['isBD'] == true))
          'asset:${image.replaceFirst('tag_', 'role_badge_')}',
    ];
