import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/meal_plan.dart';
import '../providers/providers.dart';
import '../repositories/meal_plan_repository.dart';

class MealPlanNotifier extends AsyncNotifier<List<MealPlanEntryModel>> {
  @override
  Future<List<MealPlanEntryModel>> build() => ref
      .read(mealPlanRepositoryProvider)
      .getMealPlanForWeek(ref.watch(selectedWeekProvider));

  /// Makes a change and loads the selected week again.
  Future<void> _change(
    Future<void> Function(MealPlanRepository repository, DateTime week) change,
  ) async {
    state = await AsyncValue.guard(() async {
      final repository = ref.read(mealPlanRepositoryProvider);
      final week = ref.read(selectedWeekProvider);
      await change(repository, week);
      return repository.getMealPlanForWeek(week);
    });
  }

  Future<void> addMealWithSides({
    required DateTime date,
    required String mealType,
    required String mainRecipeId,
    required int mainServings,
    required List<({String recipeId, int servings})> sides,
  }) => _change(
    (repository, week) => repository.addMealWithSides(
      weekStartDate: week,
      date: date,
      mealType: mealType,
      mainRecipeId: mainRecipeId,
      mainServings: mainServings,
      sides: sides,
    ),
  );

  Future<void> removeRecipeFromMeal(String entryRecipeId) => _change(
    (repository, _) => repository.removeRecipeFromMeal(entryRecipeId),
  );

  Future<void> updateServings(String entryRecipeId, int servings) => _change(
    (repository, _) => repository.updateServings(entryRecipeId, servings),
  );
}
