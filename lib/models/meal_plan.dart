import 'recipe.dart';

class MealPlanEntryRecipeModel {
  final String id;
  final Recipe recipe;
  final int servings;
  final List<MealPlanEntryRecipeModel> sides;

  MealPlanEntryRecipeModel({
    required this.id,
    required this.recipe,
    required this.servings,
    this.sides = const [],
  });
}

class MealPlanEntryModel {
  final String id;
  final DateTime date;
  final String mealType;
  final List<MealPlanEntryRecipeModel> recipes;

  MealPlanEntryModel({
    required this.id,
    required this.date,
    required this.mealType,
    required this.recipes,
  });
}
