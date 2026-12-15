import 'package:flutter/material.dart';

class CheckInReward {
  final String label;
  final String? assetPath;
  final IconData fallbackIcon;
  final Color iconColor;

  const CheckInReward({
    required this.label,
    this.assetPath,
    this.fallbackIcon = Icons.card_giftcard,
    this.iconColor = const Color(0xFFE5A100),
  });
}

const List<CheckInReward> kDefaultRewards = [
  CheckInReward(label: 'X7 Day', fallbackIcon: Icons.workspace_premium),
  CheckInReward(label: '1000 Coins', fallbackIcon: Icons.monetization_on),
  CheckInReward(label: 'X3 Day', fallbackIcon: Icons.pets),
  CheckInReward(label: '3000 Coins', fallbackIcon: Icons.monetization_on),
  CheckInReward(label: 'X3 Day', fallbackIcon: Icons.wallpaper),
  CheckInReward(label: '4000 Coins', fallbackIcon: Icons.monetization_on),
  CheckInReward(label: 'X3 Day', fallbackIcon: Icons.filter_frames),
];

Future<void> showDailyCheckIn(
  BuildContext context, {
  required int currentDay,
  required Future<void> Function(int day) onReceive,
  List<CheckInReward> rewards = kDefaultRewards,
  bool alreadyClaimedToday = false,
}) {
  return showDialog(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black54,
    builder: (_) => DailyCheckInDialog(
      currentDay: currentDay,
      rewards: rewards,
      alreadyClaimedToday: alreadyClaimedToday,
      onReceive: onReceive,
    ),
  );
}

class DailyCheckInDialog extends StatefulWidget {
  final int currentDay;
  final List<CheckInReward> rewards;
  final bool alreadyClaimedToday;
  final Future<void> Function(int day) onReceive;

  const DailyCheckInDialog({
    super.key,
    required this.currentDay,
    required this.rewards,
    required this.onReceive,
    this.alreadyClaimedToday = false,
  });

  @override
  State<DailyCheckInDialog> createState() => _DailyCheckInDialogState();
}

class _DailyCheckInDialogState extends State<DailyCheckInDialog> {
  late bool _claimed = widget.alreadyClaimedToday;
  bool _loading = false;

  _DayState _stateOf(int day) {
    if (day < widget.currentDay) return _DayState.done;
    if (day == widget.currentDay) {
      return _claimed ? _DayState.done : _DayState.today;
    }
    return _DayState.locked;
  }

  Future<void> _receive() async {
    if (_claimed || _loading) return;
    setState(() => _loading = true);
    try {
      await widget.onReceive(widget.currentDay);
      if (mounted) setState(() => _claimed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 64, 12, 14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFF3CC), Color(0xFFFFE9D6)],
              ),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: const Color(0xFFFFB4A2), width: 3),
              boxShadow: const [
                BoxShadow(
                    color: Colors.black38, blurRadius: 18, offset: Offset(0, 8)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _row([1, 2, 3, 4], const [1, 1, 1, 1]),
                const SizedBox(height: 8),
                _row([5, 6, 7], const [1, 1, 2]),
                const SizedBox(height: 14),
                _receiveButton(),
                const SizedBox(height: 8),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'You will get reward at the first time you login each day. '
                    'If you interrupt your login, the reward will be calculated '
                    'from the first day when you login again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10.5, color: Color(0xFF9A8A8A)),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: -4,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6A2BD9),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.event_available,
                          color: Colors.white, size: 16),
                      SizedBox(width: 6),
                      Text('DAILY REWARDS',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  '7-Day Check-In',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    color: Color(0xFFFFC928),
                    shadows: [
                      Shadow(
                          color: Color(0xFF4B1A9E),
                          blurRadius: 0,
                          offset: Offset(2, 2)),
                      Shadow(
                          color: Color(0xFF4B1A9E),
                          blurRadius: 0,
                          offset: Offset(-2, -2)),
                      Shadow(
                          color: Color(0xFF4B1A9E),
                          blurRadius: 0,
                          offset: Offset(2, -2)),
                      Shadow(
                          color: Color(0xFF4B1A9E),
                          blurRadius: 0,
                          offset: Offset(-2, 2)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(List<int> days, List<int> flex) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < days.length; i++)
          Expanded(
            flex: flex[i],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: _dayCard(days[i]),
            ),
          ),
      ],
    );
  }

  Widget _dayCard(int day) {
    final state = _stateOf(day);
    final reward = widget.rewards[day - 1];
    final isDone = state == _DayState.done;
    final isToday = state == _DayState.today;
    final isLocked = state == _DayState.locked;

    return Column(
      children: [
        Text('Day$day',
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFF5A4A4A))),
        const SizedBox(height: 3),
        Container(
          height: 92,
          decoration: BoxDecoration(
            color: isDone ? const Color(0xFFE4E4E8) : const Color(0xFFFFE9B8),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isToday ? const Color(0xFF6A2BD9) : Colors.transparent,
              width: 2.5,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isToday) const SizedBox(height: 10),
                  _rewardImage(reward, dim: isDone),
                  if (isDone)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8E7A99),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text('Done',
                          style: TextStyle(color: Colors.white, fontSize: 10)),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    reward.label,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF3B2A2A)),
                  ),
                ],
              ),
              if (isDone)
                const Positioned(
                  top: 14,
                  child: CircleAvatar(
                    radius: 15,
                    backgroundColor: Color(0xFF22C7C7),
                    child: Icon(Icons.check, color: Colors.white, size: 20),
                  ),
                ),
              if (isLocked)
                const Positioned(
                  top: 5,
                  right: 6,
                  child: Icon(Icons.lock, size: 15, color: Color(0xFF9A7BC0)),
                ),
              if (isToday)
                Positioned(
                  top: 0,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFF4D4D),
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(10),
                      ),
                    ),
                    child: const Text('Today',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rewardImage(CheckInReward r, {bool dim = false}) {
    final child = r.assetPath != null
        ? Image.asset(r.assetPath!, width: 44, height: 44, fit: BoxFit.contain)
        : Icon(r.fallbackIcon, size: 40, color: r.iconColor);
    return Opacity(opacity: dim ? 0.45 : 1, child: child);
  }

  Widget _receiveButton() {
    final disabled = _claimed;
    return GestureDetector(
      onTap: disabled ? null : _receive,
      child: Container(
        height: 56,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: disabled
                ? [const Color(0xFFBDB3C9), const Color(0xFF9E93AD)]
                : [const Color(0xFFB13BE8), const Color(0xFF6A2BD9)],
          ),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: const Color(0xFFFFD27A), width: 2.5),
        ),
        alignment: Alignment.center,
        child: _loading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                    strokeWidth: 3, color: Colors.white),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(disabled ? 'Received' : 'Receive',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w900)),
                  if (!disabled) ...[
                    const SizedBox(width: 10),
                    const CircleAvatar(
                      radius: 14,
                      backgroundColor: Color(0xFFFFD27A),
                      child: Icon(Icons.arrow_forward,
                          size: 18, color: Color(0xFF6A2BD9)),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

enum _DayState { done, today, locked }
