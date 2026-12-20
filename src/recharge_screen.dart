import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

// TODO: اپنے اصل اکاؤنٹ کی تفصیل یہاں لکھیں
const kAccounts = {
  'easypaisa': {'label': 'EasyPaisa', 'number': '03056182508', 'name': 'YOUR NAME'},
  'jazzcash': {'label': 'JazzCash', 'number': '03056182508', 'name': 'YOUR NAME'},
};

// پیک (کوائنز) -> قیمت (ڈالر)
const kPackPriceUsd = {400000: 1, 2000000: 5};

// TODO: ڈالر سے روپے کا ریٹ اپنی مرضی سے رکھیں
const kPkrPerUsd = 290;

class RechargeScreen extends StatefulWidget {
  final int packCoins; // 400000 یا 2000000
  const RechargeScreen({super.key, required this.packCoins});

  @override
  State<RechargeScreen> createState() => _RechargeScreenState();
}

class _RechargeScreenState extends State<RechargeScreen> {
  String _method = 'easypaisa';
  final _txnCtrl = TextEditingController();
  File? _shot;
  bool _busy = false;

  @override
  void dispose() {
    _txnCtrl.dispose();
    super.dispose();
  }

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _pick() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
      maxWidth: 1280,
    );
    if (x != null) setState(() => _shot = File(x.path));
  }

  Future<void> _submit() async {
    final user = FirebaseAuth.instance.currentUser;
    final txn = _txnCtrl.text
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (user == null) return _msg('پہلے لاگ اِن کریں');
    if (txn.length < 6) return _msg('درست ٹرانزیکشن آئی ڈی لکھیں');
    if (_shot == null) return _msg('اسکرین شاٹ شامل کریں');

    setState(() => _busy = true);
    try {
      // ڈاکومنٹ کی آئی ڈی = method_txn، اس سے ایک ٹرانزیکشن دوبارہ استعمال نہیں ہو سکتی
      final id = '${_method}_$txn';
      final ref = FirebaseStorage.instance
          .ref('recharge_screenshots/${user.uid}/$id.jpg');
      await ref.putFile(_shot!);
      final url = await ref.getDownloadURL();

      await FirebaseFirestore.instance
          .collection('recharge_requests')
          .doc(id)
          .set({
        'userId': user.uid,
        'packCoins': widget.packCoins,
        'amountUsd': kPackPriceUsd[widget.packCoins],
        'method': _method,
        'txnId': txn,
        'screenshotUrl': url,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      _msg('ریکوئسٹ بھیج دی گئی، منظوری کے بعد کوائنز مل جائیں گے');
      Navigator.pop(context);
    } on FirebaseException catch (e) {
      _msg(e.code == 'permission-denied'
          ? 'یہ ٹرانزیکشن آئی ڈی پہلے استعمال ہو چکی ہے'
          : 'خرابی: ${e.message}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usd = kPackPriceUsd[widget.packCoins] ?? 0;
    final acc = kAccounts[_method]!;

    return Scaffold(
      appBar: AppBar(title: const Text('Recharge')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: Text('${widget.packCoins} Coins',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('\$$usd  (تقریباً Rs ${usd * kPkrPerUsd})'),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: kAccounts.entries
                .map((e) => ChoiceChip(
                      label: Text(e.value['label']!),
                      selected: _method == e.key,
                      onSelected: (_) => setState(() => _method = e.key),
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              title: Text(acc['number']!),
              subtitle: Text(acc['name']!),
              trailing: IconButton(
                icon: const Icon(Icons.copy),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: acc['number']!));
                  _msg('نمبر کاپی ہو گیا');
                },
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('اوپر والے نمبر پر رقم بھیجیں، پھر نیچے ٹرانزیکشن آئی ڈی اور اسکرین شاٹ جمع کرائیں۔'),
          ),
          TextField(
            controller: _txnCtrl,
            decoration: const InputDecoration(
              labelText: 'Transaction ID',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.image),
            label: Text(_shot == null ? 'اسکرین شاٹ چنیں' : 'اسکرین شاٹ منتخب ہو گیا'),
          ),
          if (_shot != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Image.file(_shot!, height: 160),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Submit'),
          ),
        ],
      ),
    );
  }
}
