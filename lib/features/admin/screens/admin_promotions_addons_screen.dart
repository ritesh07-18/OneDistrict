import 'package:flutter/material.dart';

class AdminPromotionsAddonsScreen extends StatefulWidget {
  const AdminPromotionsAddonsScreen({super.key});

  @override
  State<AdminPromotionsAddonsScreen> createState() => _AdminPromotionsAddonsScreenState();
}

class _AdminPromotionsAddonsScreenState extends State<AdminPromotionsAddonsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Promotions & Campaigns'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: const Center(
        child: Text('No active promotions or campaigns.'),
      ),
    );
  }
}
