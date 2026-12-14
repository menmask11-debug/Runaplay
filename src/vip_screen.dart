import 'package:flutter/material.dart';
import 'vip_data.dart';

/// استعمال:
///   Navigator.push(context, MaterialPageRoute(
///     builder: (_) => VipScreen(isSvip: false, onBuy: (tier) { /* خریداری */ })));
///   VipScreen(isSvip: true, ...)  // SVIP کے لیے
class VipScreen extends StatefulWidget {
  final bool isSvip;
  final void Function(VipTier tier)? onBuy;

  const VipScreen({super.key, required this.isSvip, this.onBuy});

  @override
  State<VipScreen> createState() => _VipScreenState();
}

class _VipScreenState extends State<VipScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tc;
  List<VipTier> get _tiers => widget.isSvip ? svipTiers : vipTiers;
  String get _prefix => widget.isSvip ? 'SVIP' : 'VIP';

  @override
  void initState() {
    super.initState();
    _tc = TabController(length: _tiers.length, vsync: this)
      ..addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tier = _tiers[_tc.index];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text('HunaParty',
            style: TextStyle(fontWeight: FontWeight.w600)),
        bottom: TabBar(
          controller: _tc,
          isScrollable: true,
          indicatorColor: tier.accent,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white54,
          tabs: [for (final t in _tiers) Tab(text: '$_prefix${t.level}')],
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tier.dark, const Color(0xFF070B1E)],
          ),
        ),
        child: TabBarView(
          controller: _tc,
          children: [
            for (final t in _tiers)
              _TierPage(tier: t, prefix: _prefix, isSvip: widget.isSvip),
          ],
        ),
      ),
      bottomNavigationBar: _BuyBar(
        tier: tier,
        isSvip: widget.isSvip,
        onBuy: () => widget.onBuy?.call(tier),
      ),
    );
  }
}

class _HexClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(s.width * .5, 0)
    ..lineTo(s.width, s.height * .2)
    ..lineTo(s.width, s.height * .7)
    ..lineTo(s.width * .5, s.height)
    ..lineTo(0, s.height * .7)
    ..lineTo(0, s.height * .2)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> old) => false;
}

class _TierPage extends StatelessWidget {
  final VipTier tier;
  final String prefix;
  final bool isSvip;
  const _TierPage(
      {required this.tier, required this.prefix, required this.isSvip});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 150, 16, 24),
      child: Column(
        children: [
          ClipPath(
            clipper: _HexClipper(),
            child: Container(
              width: 150,
              height: 165,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [tier.accent, tier.dark],
                ),
              ),
              child: Text('$prefix${tier.level}',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                  )),
            ),
          ),
          const SizedBox(height: 10),
          Text(tier.name,
              style: TextStyle(
                  color: tier.accent,
                  fontSize: 20,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 18),
          Text('$prefix${tier.level} Privileges',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: isSvip ? 3 : 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: isSvip ? .85 : 1.2,
            children: [
              for (final p in tier.privileges)
                _PrivilegeTile(tier: tier, privilege: p, isSvip: isSvip),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrivilegeTile extends StatelessWidget {
  final VipTier tier;
  final VipPrivilege privilege;
  final bool isSvip;
  const _PrivilegeTile(
      {required this.tier, required this.privilege, required this.isSvip});

  @override
  Widget build(BuildContext context) {
    final isReward = privilege.label == 'Daily Reward';
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(.35),
        border: Border.all(color: tier.accent, width: 1.6),
        borderRadius: isSvip
            ? const BorderRadius.vertical(
                top: Radius.circular(40), bottom: Radius.circular(12))
            : BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(privilege.icon, color: tier.accent, size: 36),
          const SizedBox(height: 6),
          Text(privilege.label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 12)),
          if (isReward)
            Text('${tier.dailyReward}/Day',
                style: TextStyle(color: tier.accent, fontSize: 12)),
        ],
      ),
    );
  }
}

class _BuyBar extends StatelessWidget {
  final VipTier tier;
  final bool isSvip;
  final VoidCallback onBuy;
  const _BuyBar(
      {required this.tier, required this.isSvip, required this.onBuy});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        color: const Color(0xFF070B1E),
        child: Row(
          children: [
            if (!isSvip) ...[
              Text(tier.price,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800)),
              const Text(' / 30 Days',
                  style: TextStyle(color: Colors.white60, fontSize: 14)),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Material(
                borderRadius: BorderRadius.circular(28),
                clipBehavior: Clip.antiAlias,
                child: Ink(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                        colors: [Color(0xFFFF4F9A), Color(0xFFFF9A3C)]),
                  ),
                  child: InkWell(
                    onTap: onBuy,
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      child: Text(isSvip ? 'Get SVIP' : 'Buy',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
