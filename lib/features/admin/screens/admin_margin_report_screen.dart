import 'package:flutter/material.dart';

class AdminMarginReportScreen extends StatefulWidget {
  const AdminMarginReportScreen({super.key});

  @override
  State<AdminMarginReportScreen> createState() => _AdminMarginReportScreenState();
}

class _AdminMarginReportScreenState extends State<AdminMarginReportScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Margin Report'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: const Center(
        child: Text('No active margin data.'),
      ),
    );
  }
}
