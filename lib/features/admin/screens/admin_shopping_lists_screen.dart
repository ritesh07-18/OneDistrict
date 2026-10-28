import 'package:flutter/material.dart';

class AdminShoppingListsScreen extends StatelessWidget {
  const AdminShoppingListsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shopping Lists'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: const Center(
        child: Text('No shopping lists available.'),
      ),
    );
  }
}
