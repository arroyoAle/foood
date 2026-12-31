import 'item.dart';

class RecipeIngredient {
  final String id;
  final Item item;
  final double quantity;
  final String units;

  RecipeIngredient({
    required this.id,
    required this.item,
    required this.quantity,
    required this.units,
  });

  String get itemId => item.id;
}
