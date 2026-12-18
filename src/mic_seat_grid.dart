// Mic seat grid for the voice room: 2 rows x 5 columns, No.1 to No.10.
import 'package:flutter/material.dart';

import 'rainbow_text.dart';

class MicSeat {
  final int number; // 1..10
  String? userId;
  String? userName;
  String? avatarUrl;
  String? frameUrl; // بیگ سے لگایا ہوا فریم
  dynamic displayId; // ID 1-99999 والوں کا نام رنگین
  bool locked;
  bool muted;
  bool speaking;

  MicSeat({
    required this.number,
    this.userId,
    this.userName,
    this.avatarUrl,
    this.frameUrl,
    this.displayId,
    this.locked = false,
    this.muted = false,
    this.speaking = false,
  });

  bool get isEmpty => userId == null;
}

List<MicSeat> emptySeats([int count = 10]) =>
    List.generate(count, (i) => MicSeat(number: i + 1));

class MicSeatGrid extends StatelessWidget {
  final List<MicSeat> seats;
  final void Function(MicSeat seat)? onTapSeat; // empty: take seat, occupied: show profile
  final void Function(MicSeat seat)? onLongPressSeat; // owner/admin: lock, mute, remove
  final String? selectedUserId; // highlighted seat (e.g. gift target)

  const MicSeatGrid({
    super.key,
    required this.seats,
    this.onTapSeat,
    this.onLongPressSeat,
    this.selectedUserId,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      itemCount: seats.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5,
        mainAxisSpacing: 10,
        crossAxisSpacing: 4,
        // مقررہ اونچائی: اسکرین کی چوڑائی بدلنے سے خانہ چھوٹا نہیں ہوتا،
        // اس لیے نیچے نام کی لکھائی کٹتی نہیں اور overflow نہیں آتا۔
        mainAxisExtent: 94,
      ),
      itemBuilder: (_, i) => _SeatTile(
        seat: seats[i],
        selected: seats[i].userId != null && seats[i].userId == selectedUserId,
        onTap: () => onTapSeat?.call(seats[i]),
        onLongPress: () => onLongPressSeat?.call(seats[i]),
      ),
    );
  }
}

const _kRingColor = Color(0xFFE9C9F2); // light pink ring
const _kLabelColor = Color(0xFFB9C4BD);

class _SeatTile extends StatelessWidget {
  final MicSeat seat;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool selected;

  const _SeatTile({
    required this.seat,
    required this.onTap,
    required this.onLongPress,
    required this.selected,
  });

  Widget _micImage({double opacity = 1}) => Padding(
        padding: const EdgeInsets.all(7),
        child: Opacity(
          opacity: opacity,
          child: Image.asset(
            'mic_seat.png',
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) =>
                const Icon(Icons.mic, color: Color(0xFFE0A526), size: 26),
          ),
        ),
      );

  Widget _inside() {
    if (seat.locked) {
      return Stack(
        alignment: Alignment.center,
        children: [
          _micImage(opacity: 0.35),
          const Icon(Icons.lock, color: Colors.white70, size: 20),
        ],
      );
    }
    if (seat.isEmpty) return _micImage();
    if (seat.avatarUrl != null) {
      return Image.network(
        seat.avatarUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Icon(Icons.person,
            color: Colors.white54, size: 26),
      );
    }
    final n = seat.userName ?? '?';
    return Center(
      child: Text(n.isNotEmpty ? n[0].toUpperCase() : '?',
          style: const TextStyle(color: Colors.white, fontSize: 18)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showFrame = !seat.isEmpty &&
        !seat.locked &&
        (seat.frameUrl ?? '').isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              _SpeakingRing(
                active: seat.speaking && !seat.muted,
                selected: selected,
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withOpacity(0.18),
                    border: Border.all(color: _kRingColor, width: 1.5),
                  ),
                  child: ClipOval(child: _inside()),
                ),
              ),
              // بیگ سے لگایا ہوا فریم، اوتار کے اوپر
              if (showFrame)
                Positioned(
                  left: -14,
                  right: -14,
                  top: -14,
                  bottom: -14,
                  child: IgnorePointer(
                    child: Image.network(
                      seat.frameUrl!,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox(),
                    ),
                  ),
                ),
              if (!seat.isEmpty && seat.muted)
                const Positioned(
                  right: -2,
                  bottom: -2,
                  child: CircleAvatar(
                    radius: 9,
                    backgroundColor: Colors.red,
                    child: Icon(Icons.mic_off, size: 11, color: Colors.white),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          RainbowText(
            seat.isEmpty ? 'No.${seat.number}' : (seat.userName ?? ''),
            enabled: !seat.isEmpty && isSpecialId(seat.displayId),
            style: TextStyle(
              color: seat.isEmpty ? _kLabelColor : Colors.white,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pulsing ring around a seat while its user is speaking.
class _SpeakingRing extends StatefulWidget {
  final bool active;
  final bool selected;
  final Widget child;
  const _SpeakingRing(
      {required this.active, required this.selected, required this.child});

  @override
  State<_SpeakingRing> createState() => _SpeakingRingState();
}

class _SpeakingRingState extends State<_SpeakingRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _SpeakingRing old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!widget.active && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: widget.selected
                ? Colors.amber
                : widget.active
                    ? const Color(0xFFFFD15A).withOpacity(0.4 + 0.6 * _c.value)
                    : Colors.transparent,
            width: 2,
          ),
        ),
        child: child,
      ),
      child: widget.child,
    );
  }
}

// Example usage inside your room page:
//
// final seats = emptySeats();
// MicSeatGrid(
//   seats: seats,
//   onTapSeat: (s) { /* s.isEmpty ? takeSeat(s.number) : openProfile(s.userId!) */ },
//   onLongPressSeat: (s) { /* show lock / mute / remove sheet for owner & admins */ },
// )
