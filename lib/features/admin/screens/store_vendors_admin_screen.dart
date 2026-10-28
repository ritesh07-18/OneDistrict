import 'package:flutter/material.dart';

class StoreVendorsAdminScreen extends StatefulWidget {
  const StoreVendorsAdminScreen({super.key});

  @override
  State<StoreVendorsAdminScreen> createState() => _StoreVendorsAdminScreenState();
}

class _StoreVendorsAdminScreenState extends State<StoreVendorsAdminScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Store Vendors'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: const Center(
        child: Text('No store vendors found.'),
      ),
    );
  }
}
