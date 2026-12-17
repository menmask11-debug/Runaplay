// مفت تفریحی پھل وہیل: کوائنز نہ خریدے جاتے ہیں، نہ بھیجے یا کیش کیے جاتے ہیں۔
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void openFruitWheel(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF103B35),
    barrierColor: Colors.black26,
    builder: (_) => const FruitWheel(),
  );
}

const icons = ['🍉', '🍆', '7'];
const multipliers = [2, 2, 8]; // جیت پر کل واپسی
// 16 خانے: تربوز 7، بینگن 7، سات 2
const slots = [0, 1, 0, 1, 2, 1, 0, 1, 0, 1, 0, 1, 2, 0, 1, 0];
const roundMs = 30000, betMs = 22000, spinEndMs = 27000;
const dailyCoins = 1000, stake = 100;

// ہر فون پر ایک راؤنڈ کا نتیجہ ایک جیسا نکلتا ہے
int slotFor(int round) => Random(round * 7919).nextInt(slots.length);
double angleFor(int round) =>
    -(slotFor(round) + 0.5) * 2 * pi / slots.length;

class FruitWheel extends StatefulWidget {
  const FruitWheel({super.key});
  @override
  State<FruitWheel> createState() => _FruitWheelState();
}

class _FruitWheelState extends State<FruitWheel> {
  SharedPreferences? prefs;
  Timer? timer;
  int coins = 0;
  int betRound = -1;
  List<int> bets = [0, 0, 0];
  String message = 'اپنا پھل چنیں';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    prefs = p;
    final saved = p.getString('wheel');
    String day = '';
    if (saved != null) {
      final m = jsonDecode(saved);
      coins = m['coins'];
      betRound = m['round'];
      bets = List<int>.from(m['bets']);
      day = m['day'];
    }
    final today = DateTime.now().toIso8601String().substring(0, 10);
    if (day != today) coins += dailyCoins;
    save(today);
    timer = Timer.periodic(const Duration(milliseconds: 50), (_) => tick());
  }

  void save([String? day]) {
    final old = prefs!.getString('wheel');
    prefs!.setString(
      'wheel',
      jsonEncode({
        'coins': coins,
        'round': betRound,
        'bets': bets,
        'day': day ?? (old == null ? '' : jsonDecode(old)['day']),
      }),
    );
  }

  void tick() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final round = now ~/ roundMs;
    final done = betRound >= 0 &&
        (round > betRound || (round == betRound && now % roundMs >= spinEndMs));
    if (done) {
      final w = slots[slotFor(betRound)];
      final won = bets[w] * multipliers[w];
      coins += won;
      message = won > 0
          ? '${icons[w]} آیا، آپ کو $won کوائنز ملے'
          : '${icons[w]} آیا، اس بار نہیں';
      betRound = -1;
      bets = [0, 0, 0];
      save();
    }
    setState(() {});
  }

  void bet(int i) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now % roundMs >= betMs || coins < stake) return;
    betRound = now ~/ roundMs;
    coins -= stake;
    bets[i] += stake;
    message = 'اگلے چکر کا انتظار کریں';
    save();
    setState(() {});
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final round = now ~/ roundMs, t = now % roundMs;
    var angle = angleFor(round - 1);
    if (t >= spinEndMs) {
      angle = angleFor(round);
    } else if (t >= betMs) {
      final x = Curves.easeOutCubic.transform((t - betMs) / (spinEndMs - betMs));
      final diff = (angleFor(round) - angle) % (2 * pi);
      angle += x * (10 * pi + diff);
    }
    final open = t < betMs;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: DefaultTextStyle(
            style: const TextStyle(color: Colors.white, fontSize: 16),
            textAlign: TextAlign.center,
            child: Column(
              children: [
                Text('مفت کوائنز: $coins'),
                const SizedBox(height: 8),
                Text(open
                    ? 'وقت باقی: ${((betMs - t) / 1000).ceil()} سیکنڈ'
                    : t < spinEndMs ? 'وہیل گھوم رہا ہے' : 'نتیجہ'),
                const Icon(Icons.arrow_drop_down,
                    color: Color(0xFFFFD23F), size: 44),
                SizedBox(
                  width: 240,
                  height: 240,
                  child: Transform.rotate(
                    angle: angle,
                    child: CustomPaint(painter: WheelPainter()),
                  ),
                ),
                const SizedBox(height: 12),
                Text(message),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFFFD23F),
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            onPressed:
                                open && coins >= stake ? () => bet(i) : null,
                            child: Text(
                              '${icons[i]}\n${multipliers[i]} گنا\nلگائے: ${bets[i]}',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'امکان: 🍉 7/16، 🍆 7/16، 7 کا 2/16\n'
                  'صرف تفریح کے لیے، ان کوائنز کی کوئی قیمت نہیں',
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class WheelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final sweep = 2 * pi / slots.length;
    const colors = [Color(0xFF2E9E5B), Color(0xFF806432), Color(0xFFD7263D)];
    for (var i = 0; i < slots.length; i++) {
      final start = -pi / 2 + i * sweep;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), start, sweep,
          true, Paint()..color = colors[slots[i]]);
      final a = start + sweep / 2;
      final text = TextPainter(
        text: TextSpan(
          text: icons[slots[i]],
          style: const TextStyle(
              fontSize: 22, color: Colors.white, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(
          canvas,
          c +
              Offset(cos(a), sin(a)) * (r * 0.8) -
              Offset(text.width / 2, text.height / 2));
    }
    canvas.drawCircle(c, r * 0.18, Paint()..color = const Color(0xFFFFD23F));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
