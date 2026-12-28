import 'package:flutter_test/flutter_test.dart';
import 'package:foood/models/recipe.dart';
import 'package:foood/models/recipe_ingredient.dart';
import 'package:foood/models/item.dart';
import 'package:foood/models/instruction.dart';
import 'package:foood/models/list_item.dart';
import 'package:foood/utils/share_utils.dart';

void main() {
  group('ShareUtils Formatting', () {
    test('formatRecipe handles empty recipe', () {
      final recipe = Recipe(
        id: '1',
        name: 'Empty',
        instructions: [],
        ingredients: [],
      );
      final text = ShareUtils.formatRecipe(recipe);
      expect(text, contains('EMPTY'));
      expect(text, contains('INGREDIENTS:'));
      expect(text, contains('INSTRUCTIONS:'));
    });

    test('formatRecipe formats ingredients and instructions correctly', () {
      final recipe = Recipe(
        id: '1',
        name: 'Pasta',
        ingredients: [
          RecipeIngredient(
            id: 'i1',
            itemId: 'item1',
            item: Item(
              id: 'item1',
              name: 'Noodles',
              defaultUnits: 'g',
              category: 'Pasta',
            ),
            quantity: 200,
            units: 'g',
          ),
        ],
        instructions: [Instruction(id: 's1', text: 'Boil water')],
      );
      final text = ShareUtils.formatRecipe(recipe);
      expect(text, contains('PASTA'));
      expect(text, contains('- 200.0 g Noodles'));
      expect(text, contains('1. Boil water'));
    });

    test('formatShoppingList formats items correctly', () {
      final items = [
        ListItem(
          id: 'li1',
          itemId: 'item1',
          item: Item(
            id: 'item1',
            name: 'Milk',
            defaultUnits: 'L',
            category: 'Dairy',
          ),
          quantityRequired: 1,
          quantityInPantry: 0,
          quantityToBuy: 1,
          units: 'L',
          selected: false,
          ordering: 0,
        ),
        ListItem(
          id: 'li2',
          itemId: 'item2',
          item: Item(
            id: 'item2',
            name: 'Eggs',
            defaultUnits: 'pcs',
            category: 'Dairy',
          ),
          quantityRequired: 6,
          quantityInPantry: 6,
          quantityToBuy: 0,
          units: 'pcs',
          selected: true,
          ordering: 1,
        ),
      ];
      final text = ShareUtils.formatShoppingList(items);
      expect(text, contains('SHOPPING LIST'));
      expect(text, contains('[ ] 1.0 L Milk'));
      expect(text, isNot(contains('Eggs'))); // Selected items are excluded
    });

    test('formatMealPlan handles empty week', () {
      final weekStart = DateTime(2023, 10, 1);
      final text = ShareUtils.formatMealPlan(weekStart, []);
      expect(text, contains('MEAL PLAN - WEEK OF Oct 1, 2023'));
      expect(text, contains('SUN, OCT 1'));
      expect(text, contains('No meals planned'));
    });
  });
}
