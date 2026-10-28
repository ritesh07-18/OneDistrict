import 'package:flutter/material.dart';

class AdminSettlementScreen extends StatefulWidget {
  const AdminSettlementScreen({super.key});

  @override
  State<AdminSettlementScreen> createState() => _AdminSettlementScreenState();
}

class _AdminSettlementScreenState extends State<AdminSettlementScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions & Settlement'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: const Center(
        child: Text('No active settlements.'),
      ),
    );
  }
}
