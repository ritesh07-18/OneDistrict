import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/widgets/grocery_shopping_lists_view.dart';

/// Admin panel: every customer shopping list across all stores, with
/// search/status/date filters and admin-only delete.
class AdminShoppingListsScreen extends StatelessWidget {
  const AdminShoppingListsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('od_admin_shopping_lists')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: const GroceryShoppingListsView(),
    );
  }
}