import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/instruction.dart';
import '../models/recipe.dart';
import '../partials/common.dart';
import '../providers/providers.dart';
import 'dialogs/ingredient_dialog.dart';

class RecipePage extends ConsumerStatefulWidget {
  const RecipePage({super.key});

  @override
  ConsumerState<RecipePage> createState() => _RecipePageState();
}

class _RecipePageState extends ConsumerState<RecipePage> {
  final _nameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _show(Widget dialog) =>
      showDialog(context: context, builder: (_) => dialog);

  void _editStep(Recipe recipe, [Instruction? old]) {
    final notifier = ref.read(recipesProvider.notifier);
    showTextDialog(
      context,
      title: old == null ? 'Add Instruction' : 'Edit Instruction',
      confirm: old == null ? 'Add' : 'Save',
      decoration: outlined('Instruction'),
      text: old?.text,
      maxLines: 5,
      submit: (text) => old == null
          ? notifier.addInstruction(recipe.id, text)
          : notifier.updateInstruction(instructionId: old.id, text: text),
    );
  }

  void _saveName(Recipe recipe) {
    if (_nameController.text.isEmpty) return;
    ref
        .read(recipesProvider.notifier)
        .updateRecipeName(recipe.id, _nameController.text);
    FocusScope.of(context).unfocus();
  }

  Future<void> _leave(Recipe recipe) async {
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unsaved Changes'),
        content: const Text(
          'You have unsaved changes to the recipe name. Would you like to save them before leaving?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save == null || !mounted) return;
    if (save) _saveName(recipe);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(selectedRecipeProvider, (_, next) {
      final name = next.value?.name;
      if (name != null &&
          _nameController.text != name &&
          !FocusScope.of(context).hasFocus) {
        _nameController.text = name;
      }
    });

    final recipeAsync = ref.watch(selectedRecipeProvider);
    final recipe = recipeAsync.value;
    if (recipe != null && _nameController.text.isEmpty) {
      _nameController.text = recipe.name;
    }
    final changed = recipe != null && _nameController.text != recipe.name;

    return PopScope(
      canPop: !changed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave(recipe!);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Recipe'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        ),
        body: recipeAsync.view(
          (recipe) => recipe == null
              ? const Center(child: Text('No recipe selected'))
              : DefaultTabController(
                  length: 2,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: TextFormField(
                          controller: _nameController,
                          decoration: InputDecoration(
                            labelText: 'Recipe Name',
                            border: const OutlineInputBorder(),
                            suffixIcon: changed
                                ? IconButton(
                                    icon: const Icon(Icons.save),
                                    onPressed: () => _saveName(recipe),
                                  )
                                : null,
                          ),
                          onFieldSubmitted: (_) => _saveName(recipe),
                        ),
                      ),
                      const TabBar(
                        tabs: [
                          Tab(text: 'Ingredients'),
                          Tab(text: 'Instructions'),
                        ],
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [_ingredients(recipe), _steps(recipe)],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _ingredients(Recipe recipe) => ListView(
    children: [
      for (final ingredient in recipe.ingredients)
        _row(
          title: ingredient.item.name,
          subtitle: Text('${ingredient.quantity} ${ingredient.units}'),
          onLongPress: () => _show(IngredientDialog(ingredient: ingredient)),
        ),
      _row(
        title: 'Add new ingredient',
        leading: const Icon(Icons.add),
        onTap: () => _show(const IngredientDialog()),
      ),
    ],
  );

  Widget _steps(Recipe recipe) => ListView(
    children: [
      for (final (i, instruction) in recipe.instructions.indexed)
        _row(
          title: instruction.text,
          leading: CircleAvatar(child: Text('${i + 1}')),
          onLongPress: () => _editStep(recipe, instruction),
        ),
      _row(
        title: 'Add new instruction',
        leading: const Icon(Icons.add),
        onTap: () => _editStep(recipe),
      ),
    ],
  );

  Widget _row({
    required String title,
    Widget? subtitle,
    Widget? leading,
    VoidCallback? onTap,
    VoidCallback? onLongPress,
  }) => Card(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(title),
      subtitle: subtitle,
      leading: leading,
      onTap: onTap,
      onLongPress: onLongPress,
    ),
  );
}
