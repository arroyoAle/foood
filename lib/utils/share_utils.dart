import 'package:share_plus/share_plus.dart';
import '../models/recipe.dart';
import '../models/meal_plan.dart';
import '../models/list_item.dart';
import 'package:intl/intl.dart';

class ShareUtils {
  static Future<void> shareRecipe(Recipe recipe) async {
    await Share.share(formatRecipe(recipe), subject: 'Recipe: ${recipe.name}');
  }

  static String formatRecipe(Recipe recipe) {
    final buffer = StringBuffer();
    buffer.writeln(recipe.name.toUpperCase());
    buffer.writeln();

    buffer.writeln('INGREDIENTS:');
    for (final ingredient in recipe.ingredients) {
      buffer.writeln(
        '- ${ingredient.quantity} ${ingredient.units} ${ingredient.item.name}',
      );
    }
    buffer.writeln();

    buffer.writeln('INSTRUCTIONS:');
    for (int i = 0; i < recipe.instructions.length; i++) {
      buffer.writeln('${i + 1}. ${recipe.instructions[i].text}');
    }
    return buffer.toString();
  }

  static Future<void> shareMealPlan(
    DateTime weekStart,
    List<MealPlanEntryModel> entries,
  ) async {
    final weekFormat = DateFormat('MMM d, yyyy');
    await Share.share(
      formatMealPlan(weekStart, entries),
      subject: 'Meal Plan - Week of ${weekFormat.format(weekStart)}',
    );
  }

  static String formatMealPlan(
    DateTime weekStart,
    List<MealPlanEntryModel> entries,
  ) {
    final buffer = StringBuffer();
    final dateFormat = DateFormat('EEE, MMM d');
    final weekFormat = DateFormat('MMM d, yyyy');

    buffer.writeln('MEAL PLAN - WEEK OF ${weekFormat.format(weekStart)}');
    buffer.writeln('==============================');
    buffer.writeln();

    for (int i = 0; i < 7; i++) {
      final dayDate = weekStart.add(Duration(days: i));
      final dayEntries = entries
          .where(
            (e) =>
                e.date.year == dayDate.year &&
                e.date.month == dayDate.month &&
                e.date.day == dayDate.day,
          )
          .toList();

      buffer.writeln(dateFormat.format(dayDate).toUpperCase());

      if (dayEntries.isEmpty) {
        buffer.writeln('  No meals planned');
      } else {
        final mealTypes = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];
        for (final type in mealTypes) {
          final entry = dayEntries.where((e) => e.mealType == type).firstOrNull;
          if (entry != null && entry.recipes.isNotEmpty) {
            buffer.writeln('  $type:');
            for (final recipeEntry in entry.recipes) {
              buffer.writeln(
                '    - ${recipeEntry.recipe.name} (${recipeEntry.servings} servings)',
              );
              for (final side in recipeEntry.sides) {
                buffer.writeln(
                  '      + Side: ${side.recipe.name} (${side.servings} servings)',
                );
              }
            }
          }
        }
      }
      buffer.writeln();
    }
    return buffer.toString();
  }

  static Future<void> shareShoppingList(List<ListItem> items) async {
    await Share.share(formatShoppingList(items), subject: 'My Shopping List');
  }

  static String formatShoppingList(List<ListItem> items) {
    final buffer = StringBuffer();
    final toBuy = items.where((i) => !i.selected).toList();

    buffer.writeln('SHOPPING LIST');
    buffer.writeln('=============');
    buffer.writeln();

    if (toBuy.isEmpty) {
      buffer.writeln('Nothing to buy!');
    } else {
      for (final item in toBuy) {
        buffer.writeln(
          '[ ] ${item.quantityToBuy} ${item.units} ${item.item.name}',
        );
      }
    }
    return buffer.toString();
  }
}
