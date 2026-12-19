import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'account_login.dart';
import 'home.dart';
import 'login_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (d) => FlutterError.presentError(d);
  runApp(const RunaplayApp());
}

class RunaplayApp extends StatelessWidget {
  const RunaplayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Runaplay',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFB57F14),
        brightness: Brightness.dark,
      ),
      home: const Boot(),
    );
  }
}

/// Pehle Firebase shuru karta hai, phir login ya home dikhata hai.
class Boot extends StatefulWidget {
  const Boot({super.key});

  @override
  State<Boot> createState() => _BootState();
}

class _BootState extends State<Boot> {
  Object? _initError;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      await Firebase.initializeApp()
          .timeout(const Duration(seconds: 15));
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      if (mounted) setState(() => _initError = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_initError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Firebase shuru nahi hua:\n\n$_initError',
                textAlign: TextAlign.center),
          ),
        ),
      );
    }
    if (!_ready) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    return const AuthGate();
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _busy = false;
  String? _error;

  Future<void> _google() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final account = await GoogleSignIn().signIn();
      if (account == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final auth = await account.authentication;
      final cred = GoogleAuthProvider.credential(
        accessToken: auth.accessToken,
        idToken: auth.idToken,
      );
      final result = await FirebaseAuth.instance.signInWithCredential(cred);
      await _ensureUserDoc(result.user!);
    } catch (e) {
      _error = 'Login nahi hua: $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Naye user ke liye users/{uid} document banata hai (displayId ke saath).
  Future<void> _ensureUserDoc(User user) async {
    final ref =
        FirebaseFirestore.instance.collection('users').doc(user.uid);
    final snap = await ref.get();
    if (snap.exists && snap.data()?['displayId'] != null) return;
    final id = (1000000 + DateTime.now().millisecondsSinceEpoch % 9000000);
    await ref.set({
      'displayId': id,
      'name': user.displayName ?? 'User',
      'photo': user.photoURL,
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasData) {
          return const HomeScreen();
        }
        return LoginScreen(
          busy: _busy,
          error: _error,
          onGoogle: _google,
          onAccount: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AccountLoginScreen()),
          ),
        );
      },
    );
  }
}
