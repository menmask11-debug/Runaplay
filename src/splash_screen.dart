import 'dart:async';

import 'package:flutter/material.dart';

/// App khulte hi: pehle logo, phir naam, phir asal screen.
class SplashGate extends StatefulWidget {
  final Widget child;
  const SplashGate({super.key, required this.child});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  static const _ink = Color(0xFF5C0F1E);
  int _step = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 900), () {
      setState(() => _step = 1);
      _timer = Timer(const Duration(milliseconds: 1100), () {
        setState(() => _step = 2);
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: KeyedSubtree(
        key: ValueKey(_step),
        child: _step == 0
            ? _logo()
            : _step == 1
                ? _name()
                : widget.child,
      ),
    );
  }

  Widget _logo() => Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: Image.asset('icon.png', width: 130, height: 130),
          ),
        ),
      );

  Widget _name() => Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  Color(0xFFFF9C94),
                  Color(0xFFFFE6DA),
                  Color(0xFFFFD9CC)
                ],
                stops: [0.0, 0.4, 1.0]),
          ),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Runaplay',
                  style: TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      color: _ink)),
              SizedBox(height: 10),
              Text('Good voices. Great company.',
                  style: TextStyle(fontSize: 17, color: _ink)),
            ],
          ),
        ),
      );
}
