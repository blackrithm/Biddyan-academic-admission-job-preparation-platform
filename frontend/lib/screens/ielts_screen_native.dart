import 'package:flutter/material.dart';

class IeltsScreen extends StatelessWidget {
  const IeltsScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.language, size: 40),
                SizedBox(height: 12),
                Text('IELTS Studio'),
                SizedBox(height: 6),
                Text('এই IELTS প্রস্তুতি অংশটি ওয়েব সংস্করণে পাওয়া যায়।'),
              ],
            ),
          ),
        ),
      );
}