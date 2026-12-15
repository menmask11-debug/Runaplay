import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

Future<void> assignDisplayId(String uid, int newId) async {
  if (newId < 1 || newId > 99999) {
    throw 'آئی ڈی 1 سے 99999 کے درمیان ہو';
  }
  final db = FirebaseFirestore.instance;
  final idRef = db.collection('displayIds').doc('$newId');
  final userRef = db.collection('users').doc(uid);

  await db.runTransaction((tx) async {
    final idSnap = await tx.get(idRef);
    final userSnap = await tx.get(userRef);

    if (!userSnap.exists) throw 'یہ یوزر نہیں ملا';
    if (idSnap.exists && idSnap.data()?['uid'] != uid) {
      throw 'یہ آئی ڈی پہلے سے کسی اور کے پاس ہے';
    }

    final old = userSnap.data()?['displayId'];
    if (old != null && '$old' != '$newId') {
      tx.delete(db.collection('displayIds').doc('$old'));
    }

    tx.set(idRef, {'uid': uid, 'at': FieldValue.serverTimestamp()});
    tx.update(userRef, {'displayId': newId});
  });
}

class AssignIdScreen extends StatefulWidget {
  const AssignIdScreen({super.key});
  @override
  State<AssignIdScreen> createState() => _AssignIdScreenState();
}

class _AssignIdScreenState extends State<AssignIdScreen> {
  final uidC = TextEditingController();
  final idC = TextEditingController();
  bool loading = false;

  Future<void> submit() async {
    setState(() => loading = true);
    try {
      await assignDisplayId(uidC.text.trim(), int.parse(idC.text.trim()));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('آئی ڈی دے دی گئی')));
      uidC.clear();
      idC.clear();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$e')));
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Assign User ID')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: uidC,
              decoration: const InputDecoration(labelText: 'User UID'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: idC,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'نئی آئی ڈی (1 - 99999)'),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: loading ? null : submit,
              child: loading
                  ? const CircularProgressIndicator()
                  : const Text('Assign'),
            ),
          ],
        ),
      ),
    );
  }
}
