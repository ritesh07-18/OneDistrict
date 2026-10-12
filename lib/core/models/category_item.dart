import 'package:flutter/material.dart';

/// A business category that a listing can be filed under.
///
/// Categories drive three things: the home-page tile grid, the "browse
/// listings by category" screens, and the search keyword matching used to
/// auto-suggest a category while a user types a listing title.
///
/// The full catalogue lives in `core/constants/categories.dart`
/// ([allCategories]).
class CategoryItem {
  /// Canonical display name, e.g. `'Sweet Shop'`. Stored on `listings.category`.
  final String name;

  /// Icon shown on the category tile and in category pickers.
  final IconData icon;

  /// Tile / accent colour.
  final Color color;

  /// Listing type this category belongs to (`'Property'`, `'Vehicle'`,
  /// `'Business'`, `'Service'`). Drives which stats bucket the category
  /// appears under on the admin analytics screen.
  final String type;

  /// Lower-cased search terms that map free text onto this category.
  /// Deliberately includes common misspellings (`'resturant'`).
  final List<String> keywords;

  const CategoryItem({
    required this.name,
    required this.icon,
    required this.color,
    this.type = 'Service',
    this.keywords = const [],
  });

  /// Whether this category is part of the shipped catalogue rather than a
  /// user-typed free-text value.
  ///
  /// The three umbrella categories are predefined even though they carry no
  /// keywords, hence the explicit name check.
  bool get isPredefined =>
      keywords.isNotEmpty ||
      name == 'Properties' ||
      name == 'Vehicles' ||
      name == 'Business';
}
