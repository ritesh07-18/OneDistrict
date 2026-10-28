import 'package:flutter/material.dart';

class AdminPayoutStatementScreen extends StatefulWidget {
  final Map<String, dynamic> payout;
  const AdminPayoutStatementScreen({super.key, required this.payout});

  @override
  State<AdminPayoutStatementScreen> createState() => _AdminPayoutStatementScreenState();
}

class _AdminPayoutStatementScreenState extends State<AdminPayoutStatementScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payout Statement'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: const Center(
        child: Text('No payout statements available.'),
      ),
    );
  }
}
