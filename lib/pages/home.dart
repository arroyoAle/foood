import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../partials/common.dart';
import '../partials/dashboard_card.dart';
import '../partials/drawer.dart';
import '../partials/top_bar.dart';
import '../providers/providers.dart';

class MyHomePage extends ConsumerWidget {
  const MyHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: const TopBarPartial(title: 'Foood Home Page'),
    drawer: const DrawerPartial(currentPage: 'home_page'),
    body: Padding(
      padding: const EdgeInsets.all(8),
      child: GridView.count(
        crossAxisCount: MediaQuery.sizeOf(context).width > 600 ? 3 : 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        children: [
          DashboardCard(
            title: 'Meal Plan',
            icon: Icons.calendar_month,
            onTap: () => Navigator.pushNamed(context, '/mealPlan'),
            child: const Center(
              child: Text(
                'View this week',
                textAlign: TextAlign.center,
                style: TextStyle(fontStyle: FontStyle.italic),
              ),
            ),
          ),
          DashboardCard(
            title: 'Quick Access',
            icon: Icons.shopping_cart,
            onTap: () => Navigator.pushNamed(context, '/lists'),
            child: _shortcuts(
              ref.watch(allListsProvider),
              'No lists',
              (list) => list.name,
              (list) => openList(context, ref, list.id),
            ),
          ),
          DashboardCard(
            title: 'Recent Recipes',
            icon: Icons.history,
            onTap: () => Navigator.pushNamed(context, '/recipes'),
            child: _shortcuts(
              ref.watch(recipesProvider),
              'No recipes',
              (recipe) => recipe.name,
              (recipe) => openRecipe(context, ref, recipe.id),
            ),
          ),
        ],
      ),
    ),
  );

  /// Buttons for the first two of [all].
  Widget _shortcuts<T>(
    AsyncValue<List<T>> all,
    String none,
    String Function(T) name,
    void Function(T) open,
  ) => all.view(
    (all) => all.isEmpty
        ? Center(child: Text(none, style: const TextStyle(fontSize: 12)))
        : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final one in all.take(2))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4.0),
                  child: FilledButton.tonal(
                    onPressed: () => open(one),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      name(one),
                      style: const TextStyle(fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
          ),
  );
}
