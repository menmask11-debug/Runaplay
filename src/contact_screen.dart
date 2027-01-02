import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Contact Official۔ معلومات ایڈمن پینل سے آتی ہیں: app_config/contact
class ContactOfficialPage extends StatelessWidget {
  const ContactOfficialPage({super.key});

  Future<void> _open(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not open')));
    }
  }

  Widget _card(BuildContext context, String title, String shown, String button,
      IconData icon, String url) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset('icon.png', width: 50, height: 50),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(color: Colors.white, fontSize: 16)),
              const SizedBox(height: 4),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: shown));
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('Copied')));
                },
                child: Row(children: [
                  Flexible(
                    child: Text(shown,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFFFFD27A))),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.copy, size: 15, color: Color(0xFF9C8CFF)),
                ]),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => _open(context, url),
          child: Container(
            width: 112,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              gradient: const LinearGradient(
                  colors: [Color(0xFFFFF3C4), Color(0xFFF29A12)]),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: const Color(0xFF3A0A52)),
                const SizedBox(width: 4),
                Text(button,
                    style: const TextStyle(
                        color: Color(0xFF3A0A52),
                        fontSize: 13,
                        fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF150426),
      appBar: AppBar(
        backgroundColor: const Color(0xFF150426),
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Text('Contact Us'),
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('app_config')
            .doc('contact')
            .snapshots(),
        builder: (context, snap) {
          const grey = TextStyle(color: Colors.white60);
          if (snap.hasError) {
            return const Center(child: Text('Failed to load', style: grey));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final d = snap.data!.data() ?? {};
          final name = '${d['name'] ?? ''}'.trim();
          final title = name.isEmpty ? 'RunaPlay Official' : name;
          final tg = '${d['telegram'] ?? ''}'.trim();
          final wa = '${d['whatsapp'] ?? ''}'.trim();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Contact Official',
                  style: TextStyle(color: Colors.white, fontSize: 17)),
              const SizedBox(height: 14),
              if (tg.isNotEmpty)
                _card(context, title, '@$tg', 'Telegram', Icons.send,
                    'https://t.me/$tg'),
              if (wa.isNotEmpty)
                _card(context, title, '+$wa', 'WhatsApp', Icons.chat,
                    'https://wa.me/$wa'),
              if (tg.isEmpty && wa.isEmpty)
                const Text('Not added yet', style: grey),
            ],
          );
        },
      ),
    );
  }
}
