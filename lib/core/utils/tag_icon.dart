import 'package:flutter/material.dart';

/// Returns a Material Rounded icon for the given tag name.
///
/// Matching is case-insensitive and substring-based.
/// Falls back to [Icons.label_rounded] if no keyword matches.
IconData iconForTag(String tagName) {
  final name = tagName.toLowerCase();

  if (_containsAny(name, ['food', 'eat', 'lunch', 'dinner', 'breakfast', 'restaurant', 'cafe'])) {
    return Icons.restaurant_rounded;
  }
  if (_containsAny(name, ['travel', 'trip', 'flight', 'hotel', 'holiday', 'vacation'])) {
    return Icons.flight_rounded;
  }
  if (_containsAny(name, ['rent', 'house', 'home', 'flat', 'apartment'])) {
    return Icons.home_rounded;
  }
  if (_containsAny(name, ['grocery', 'groceries', 'market', 'supermarket'])) {
    return Icons.shopping_cart_rounded;
  }
  if (_containsAny(name, ['movie', 'film', 'cinema', 'entertainment', 'show', 'concert'])) {
    return Icons.local_movies_rounded;
  }
  if (_containsAny(name, ['gym', 'fitness', 'sport', 'game'])) {
    return Icons.sports_rounded;
  }
  if (_containsAny(name, ['medical', 'health', 'doctor', 'pharmacy', 'medicine'])) {
    return Icons.local_hospital_rounded;
  }
  if (_containsAny(name, ['party', 'celebration', 'birthday', 'wedding'])) {
    return Icons.celebration_rounded;
  }
  if (_containsAny(name, ['transport', 'cab', 'auto', 'uber', 'bus', 'metro'])) {
    return Icons.directions_car_rounded;
  }
  if (_containsAny(name, ['shopping', 'clothes', 'purchase'])) {
    return Icons.shopping_bag_rounded;
  }

  return Icons.label_rounded;
}

bool _containsAny(String haystack, List<String> needles) =>
    needles.any((n) => haystack.contains(n));
