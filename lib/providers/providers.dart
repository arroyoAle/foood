import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../data/database.dart' as db;
import '../models/list_item.dart';
import '../models/item.dart';
import '../models/recipe.dart';
import '../notifiers/all_lists_notifier.dart';
import '../notifiers/shopping_list_notifier.dart';
import '../notifiers/recipe_notifier.dart';
import '../repositories/shopping_list_repository.dart';
import '../repositories/item_repository.dart';
import '../repositories/recipe_repository.dart';
import '../repositories/meal_plan_repository.dart';
import '../models/meal_plan.dart';
import '../notifiers/meal_plan_notifier.dart';
import '../notifiers/settings_notifier.dart';

final databaseProvider = Provider<db.AppDatabase>((ref) {
  final database = db.AppDatabase();
  ref.onDispose(database.close);
  return database;
});

// Shopping list providers
final shoppingRepositoryProvider = Provider<ShoppingRepository>(
  (ref) => ShoppingRepository(ref.watch(databaseProvider)),
);

final activeShoppingListIdProvider = StateProvider<String>((ref) => '');

final shoppingListProvider =
    AsyncNotifierProvider<ShoppingListNotifier, List<ListItem>>(
      ShoppingListNotifier.new,
    );

final isReorderModeProvider = StateProvider<bool>((ref) => false);

final shoppingListUndoProvider = StateProvider<bool>((ref) => false);
final shoppingListRedoProvider = StateProvider<bool>((ref) => false);

final allListsProvider =
    AsyncNotifierProvider<AllListsNotifier, List<db.ShoppingList>>(
      AllListsNotifier.new,
    );

final listSearchQueryProvider = StateProvider<String>((ref) => '');

/// The part of [all] whose name contains [query].
AsyncValue<List<T>> _search<T>(
  AsyncValue<List<T>> all,
  String query,
  String Function(T) name,
) => all.whenData(
  (all) => [
    for (final one in all)
      if (name(one).toLowerCase().contains(query.toLowerCase())) one,
  ],
);

final filteredAllListsProvider = Provider<AsyncValue<List<db.ShoppingList>>>(
  (ref) => _search(
    ref.watch(allListsProvider),
    ref.watch(listSearchQueryProvider),
    (list) => list.name,
  ),
);

// Item providers
final itemsProvider = FutureProvider<List<Item>>((ref) {
  final database = ref.read(databaseProvider);
  return database.select(database.items).map((row) => row.toModel()).get();
});

final itemSearchQueryProvider = StateProvider<String>((ref) => '');

final filteredShoppingListProvider = Provider<AsyncValue<List<ListItem>>>(
  (ref) => _search(
    ref.watch(shoppingListProvider),
    ref.watch(itemSearchQueryProvider),
    (listItem) => listItem.item.name,
  ),
);

// Recipe providers
final recipeRepositoryProvider = Provider<RecipeRepository>(
  (ref) => RecipeRepository(ref.watch(databaseProvider)),
);

final activeRecipeIdProvider = StateProvider<String>((ref) => '');

final recipesProvider = AsyncNotifierProvider<RecipeNotifier, List<Recipe>>(
  RecipeNotifier.new,
);

final selectedRecipeProvider = Provider<AsyncValue<Recipe?>>((ref) {
  final id = ref.watch(activeRecipeIdProvider);
  return ref
      .watch(recipesProvider)
      .whenData((all) => all.where((recipe) => recipe.id == id).firstOrNull);
});

// Meal Plan providers
final mealPlanRepositoryProvider = Provider<MealPlanRepository>(
  (ref) => MealPlanRepository(
    ref.watch(databaseProvider),
    ref.watch(recipeRepositoryProvider),
  ),
);

final selectedWeekProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now().toUtc();
  // The most recent Monday, which is weekday 1.
  return DateTime.utc(now.year, now.month, now.day - now.weekday + 1);
});

final mealPlanProvider =
    AsyncNotifierProvider<MealPlanNotifier, List<MealPlanEntryModel>>(
      MealPlanNotifier.new,
    );

// Settings providers
final funkyMonkeyModeProvider = NotifierProvider<FunkyMonkeyModeNotifier, bool>(
  FunkyMonkeyModeNotifier.new,
);
