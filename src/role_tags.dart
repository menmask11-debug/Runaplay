import 'package:flutter/material.dart';

const _roleTags = [
  ('isManager', 'tag_manager.png'),
  ('isSuperAdmin', 'tag_super_admin.png'),
  ('isStaffAdmin', 'tag_admin.png'),
  ('isBdLeader', 'tag_bd_leader.png'),
  ('isBd', 'tag_bd.png'),
  ('isAgency', 'tag_agency.png'),
  ('isHost', 'tag_host.png'),
  ('isCs', 'tag_cs.png'),
  ('isAssistant', 'tag_assistant.png'),
  ('isCoinSeller', 'tag_coin_seller.png'),
];

List<Widget> roleTags(Map<String, dynamic> d) => [
      for (final (flag, image) in _roleTags)
        if (d[flag] == true || (flag == 'isBd' && d['isBD'] == true))
          Image.asset(image, height: 24),
    ];
