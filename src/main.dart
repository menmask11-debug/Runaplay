import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'room.dart';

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
  await Firebase.initializeApp(options: kFirebaseOptions);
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
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF8E44FF),
        useMaterial3: true,
      ),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          if (snap.data == null) return const LoginScreen();
          return const HomeScreen();
        },
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final google = await GoogleSignIn(serverClientId: kWebClientId).signIn();
      if (google == null) {
        setState(() => _busy = false);
        return;
      }
      final auth = await google.authentication;
      final cred = GoogleAuthProvider.credential(
        idToken: auth.idToken,
        accessToken: auth.accessToken,
      );
      final result = await FirebaseAuth.instance.signInWithCredential(cred);
      final user = result.user!;
      final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
      final doc = await ref.get();
      if (!doc.exists) {
        await ref.set({
          'name': user.displayName ?? 'User',
          'photo': user.photoURL ?? '',
          'coins': 1000,
          'diamonds': 0,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      setState(() => _error = e.toString());
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🎙️', style: TextStyle(fontSize: 72)),
              const SizedBox(height: 12),
              const Text('Runaplay',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('Live voice rooms with friends'),
              const SizedBox(height: 40),
              _busy
                  ? const CircularProgressIndicator()
                  : FilledButton.icon(
                      onPressed: _signIn,
                      icon: const Icon(Icons.login),
                      label: const Text('Continue with Google'),
                    ),
              if (_error != null) ...[
                const SizedBox(height: 20),
                Text(_error!,
                    style: const TextStyle(color: Colors.redAccent),
                    textAlign: TextAlign.center),
              ],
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_tab == 0 ? 'Rooms' : 'Profile')),
      body: _tab == 0 ? const RoomsTab() : const ProfileTab(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.mic), label: 'Rooms'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
        ],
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

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref.snapshots(),
      builder: (context, snap) {
        final d = snap.data?.data() ?? {};
        final coins = (d['coins'] ?? 0) as num;
        final diamonds = (d['diamonds'] ?? 0) as num;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: CircleAvatar(
                radius: 44,
                backgroundImage: (user.photoURL ?? '').isNotEmpty
                    ? NetworkImage(user.photoURL!)
                    : null,
                child: (user.photoURL ?? '').isEmpty
                    ? const Icon(Icons.person, size: 44)
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(user.displayName ?? '',
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
            ),
            Center(child: Text(user.email ?? '')),
            const SizedBox(height: 24),
            Card(
              child: ListTile(
                leading: const Text('🪙', style: TextStyle(fontSize: 28)),
                title: Text('Coins: ${coins.toInt()}'),
                subtitle: const Text('Used to send gifts'),
                trailing: TextButton(
                  onPressed: () => ref.set(
                      {'coins': FieldValue.increment(500)},
                      SetOptions(merge: true)),
                  child: const Text('+500 test'),
                ),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Text('💎', style: TextStyle(fontSize: 28)),
                title: Text('Diamonds: ${diamonds.toInt()}'),
                subtitle: const Text('Earned from gifts you receive'),
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () async {
                await GoogleSignIn().signOut();
                await FirebaseAuth.instance.signOut();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ],
        );
      },
    );
  }
}
