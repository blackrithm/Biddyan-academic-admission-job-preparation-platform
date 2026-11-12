import 'package:flutter/material.dart';

class IqTestScreen extends StatelessWidget {
  const IqTestScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.psychology_outlined, size: 40),
                SizedBox(height: 12),
                Text('IQ Test'),
                SizedBox(height: 6),
                Text('এই IQ Test অংশটি ওয়েব সংস্করণে পাওয়া যায়।'),
              ],
            ),
          ),
        ),
      );
}