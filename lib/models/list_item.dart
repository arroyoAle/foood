import 'item.dart';

class ListItem {
  final String id;
  final Item item;
  final double quantityRequired;
  final double quantityInPantry;
  final double quantityToBuy;
  final String units;
  final bool selected;
  final int ordering;

  ListItem({
    required this.id,
    required this.item,
    required this.quantityRequired,
    required this.quantityInPantry,
    required this.quantityToBuy,
    required this.units,
    required this.selected,
    required this.ordering,
  });

  String get itemId => item.id;

  ListItem withSelected(bool selected) => ListItem(
    id: id,
    item: item,
    quantityRequired: quantityRequired,
    quantityInPantry: quantityInPantry,
    quantityToBuy: quantityToBuy,
    units: units,
    selected: selected,
    ordering: ordering,
  );
}
