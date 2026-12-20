import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// TODO: اکاؤنٹ کا نام یہاں لکھیں (YOUR NAME کی جگہ)
const kAccounts = {
  'easypaisa': {'label': 'EasyPaisa', 'number': '03056182508', 'name': 'Manzoor Elahi'},
  'jazzcash': {'label': 'JazzCash', 'number': '03056182508', 'name': 'Manzoor Elahi'},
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
  final _senderCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _txnCtrl.dispose();
    _senderCtrl.dispose();
    super.dispose();
  }

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _submit() async {
    final user = FirebaseAuth.instance.currentUser;
    final txn = _txnCtrl.text
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final sender = _senderCtrl.text.trim();
    if (user == null) return _msg('پہلے لاگ اِن کریں');
    if (txn.length < 6) return _msg('درست ٹرانزیکشن آئی ڈی لکھیں');
    if (!RegExp(r'^03\d{9}$').hasMatch(sender)) {
      return _msg('اپنا وہ نمبر لکھیں جس سے رقم بھیجی (03XXXXXXXXX)');
    }

    setState(() => _busy = true);
    try {
      // ڈاکومنٹ کی آئی ڈی = method_txn، اس سے ایک ٹرانزیکشن دوبارہ استعمال نہیں ہو سکتی
      final id = '${_method}_$txn';
      await FirebaseFirestore.instance
          .collection('recharge_requests')
          .doc(id)
          .set({
        'userId': user.uid,
        'packCoins': widget.packCoins,
        'amountUsd': kPackPriceUsd[widget.packCoins],
        'method': _method,
        'txnId': txn,
        'senderNumber': sender,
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
            child: Text(
                'اوپر والے نمبر پر رقم بھیجیں، پھر نیچے ٹرانزیکشن آئی ڈی اور اپنا نمبر لکھ کر جمع کرائیں۔'),
          ),
          TextField(
            controller: _txnCtrl,
            decoration: const InputDecoration(
              labelText: 'Transaction ID',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _senderCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Your number (جس سے رقم بھیجی)',
              hintText: '03XXXXXXXXX',
              border: OutlineInputBorder(),
            ),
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
