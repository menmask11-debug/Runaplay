import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'account_login.dart';
import 'create_profile_screen.dart';
import 'home_tab.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'room.dart';
import 'social.dart';
import 'splash_screen.dart';
import 'theme.dart';
import 'user_id.dart';
import 'community_screen.dart';

const String kWebClientId =
    '1035634115889-4ros175ck6k059tvo7ula48poijjmmsh.apps.googleusercontent.com';

const FirebaseOptions kFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyCiYGrvpBSjHNmYDUJxZGmm6aALyXUhVa4',
  appId: '1:1035634115889:android:43f0243a78248ec6ee5c10',
  messagingSenderId: '1035634115889',
  projectId: 'runaplay-a79a2',
  storageBucket: 'runaplay-a79a2.firebasestorage.app',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? initError;
  try {
    await Firebase.initializeApp(options: kFirebaseOptions)
        .timeout(const Duration(seconds: 15));
  } catch (e) {
    initError = e;
  }
  if (initError != null) {
    runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Firebase shuru nahi hua:\n\n$initError',
                textAlign: TextAlign.center),
          ),
        ),
      ),
    ));
    return;
  }
  runApp(const RunaplayApp());
}

class RunaplayApp extends StatelessWidget {
  const RunaplayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RunaPlay',
      debugShowCheckedModeBanner: false,
      theme: runaplayTheme(),
      home: SplashGate(
          child: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          if (snap.data == null) return const LoginGate();
          return ProfileGate(key: ValueKey(snap.data!.uid), uid: snap.data!.uid);
        },
      )),
    );
  }
}

/// Profile bani ho to Home, warna Create Profile.
class ProfileGate extends StatefulWidget {
  final String uid;
  const ProfileGate({super.key, required this.uid});

  @override
  State<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {
  late final _doc = FirebaseFirestore.instance
      .collection('users')
      .doc(widget.uid)
      .snapshots();
  bool _claimed = false;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _doc,
      builder: (context, snap) {
        final d = snap.data;
        // cache mein na mile to server ka intezar karein
        if (d == null || (!d.exists && d.metadata.isFromCache)) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (!d.exists) return const CreateProfileScreen();
        if (!_claimed) {
          _claimed = true;
          claimDevice(widget.uid);
          ensureDisplayId();
        }
        return const HomeScreen();
      },
    );
  }
}

// Google sign-in ka kaam yahan hai, nazar aane wali screen login_screen.dart mein hai
class LoginGate extends StatefulWidget {
  const LoginGate({super.key});

  @override
  State<LoginGate> createState() => _LoginGateState();
}

class _LoginGateState extends State<LoginGate> {
  bool _busy = false;
  String? _error;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final signIn = GoogleSignIn(serverClientId: kWebClientId);
      await signIn.signOut(); // har dafa Gmail ki list aaye
      final google = await signIn.signIn();
      if (google == null) {
        setState(() => _busy = false);
        return;
      }
      final auth = await google.authentication;
      final cred = GoogleAuthProvider.credential(
        idToken: auth.idToken,
        accessToken: auth.accessToken,
      );
      await FirebaseAuth.instance.signInWithCredential(cred);
    } catch (e) {
      setState(() => _error = e.toString());
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return LoginScreen(
      onGoogle: _signIn,
      onAccount: () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => const AccountLoginScreen())),
      busy: _busy,
      error: _error,
    );
  }
}

/// Neeche ki bar ka ek option: icon + naam. Chuna hua sabz, baqi grey.
class _NavItem extends StatelessWidget {
  final String name;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _NavItem(this.name, this.label, this.selected, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                selected ? 'nav_${name}_on.png' : 'nav_$name.png',
                width: 34,
                height: 34,
                gaplessPlayback: true,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? const Color(0xFF0B5410)
                      : const Color(0xFF4A3B14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  void _select(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        top: _tab != 2 && _tab != 3, // Me: cover tasveer status bar ke peeche tak
        child: IndexedStack(
          index: _tab,
          children: const [
            HomeTab(),
            CommunityTab(),
            ChatTab(),
            MeTab(),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        // neeche wali bar ka golden rang
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE9A3), Color(0xFFF2C94C), Color(0xFFD9A42B)],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('nav_bar_top.png',
                  width: double.infinity, fit: BoxFit.fitWidth),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    _NavItem('home', 'Home', _tab == 0, () => _select(0)),
                    _NavItem(
                        'community', 'Community', _tab == 1, () => _select(1)),
                    _NavItem('chat', 'Message', _tab == 2, () => _select(2)),
                    _NavItem('me', 'Profile', _tab == 3, () => _select(3)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RoomsTab extends StatelessWidget {
  const RoomsTab({super.key});

  Future<void> _create(BuildContext context) async {
    final ctrl = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('New room'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Room name'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, ctrl.text.trim()),
              child: const Text('Create')),
        ],
      ),
    );
    if (title == null || title.isEmpty) return;
    final user = FirebaseAuth.instance.currentUser!;
    final ref = await FirebaseFirestore.instance.collection('rooms').add({
      'title': title,
      'hostId': user.uid,
      'hostName': user.displayName ?? 'Host',
      'createdAt': FieldValue.serverTimestamp(),
    });
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            RoomScreen(roomId: ref.id, title: title, hostId: user.uid),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stream = FirebaseFirestore.instance
        .collection('rooms')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();
    return Scaffold(
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Error: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(
                child: Text('No rooms yet. Tap + to create one.'));
          }
          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final d = docs[i].data();
              return ListTile(
                leading: const CircleAvatar(child: Icon(Icons.graphic_eq)),
                title: Text(d['title'] ?? ''),
                subtitle: Text('Host: ${d['hostName'] ?? ''}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RoomScreen(
                      roomId: docs[i].id,
                      title: d['title'] ?? '',
                      hostId: d['hostId'] ?? '',
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _create(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}
