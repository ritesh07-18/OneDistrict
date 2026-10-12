import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/widgets/grocery_shopping_lists_view.dart';

/// Staff screen to view and respond to customer shopping list uploads.
class GroceryListRequestsScreen extends StatelessWidget {
  final GroceryStore store;
  const GroceryListRequestsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      appBar: AppBar(title: Text(tr('od_list_requests'))),
      body: GroceryShoppingListsView(storeId: store.id),
    );
  }
}