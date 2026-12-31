import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../partials/common.dart';
import '../partials/drawer.dart';
import '../partials/top_bar.dart';
import '../providers/providers.dart';

class AllRecipesPage extends ConsumerWidget {
  const AllRecipesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: const TopBarPartial(title: 'Recipes Home Page'),
    drawer: const DrawerPartial(currentPage: 'recipes_page'),
    body: ref
        .watch(recipesProvider)
        .view(
          (recipes) => recipes.isEmpty
              ? const Center(child: Text('No recipes yet'))
              : ListView(
                  children: [
                    for (final recipe in recipes)
                      ListTile(
                        title: Text(recipe.name),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () => openRecipe(context, ref, recipe.id),
                      ),
                  ],
                ),
        ),
    floatingActionButton: FloatingActionButton(
      onPressed: () => showTextDialog(
        context,
        title: 'New Recipe',
        decoration: const InputDecoration(hintText: 'Recipe name'),
        confirm: 'Create',
        submit: ref.read(recipesProvider.notifier).createRecipe,
      ),
      tooltip: 'Add New Recipe',
      child: const Icon(Icons.add),
    ),
  );
}
