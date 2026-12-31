import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/recipe.dart';
import '../../partials/common.dart';
import '../../providers/providers.dart';

typedef RecipePickerResult = ({Recipe main, List<Recipe> sides});

class RecipePickerDialog extends ConsumerStatefulWidget {
  const RecipePickerDialog({super.key});

  @override
  ConsumerState<RecipePickerDialog> createState() => _RecipePickerDialogState();
}

class _RecipePickerDialogState extends ConsumerState<RecipePickerDialog> {
  bool _pickingSides = false;
  String _query = '';
  Recipe? _main;
  final Set<String> _sides = {};

  void _continue() {
    if (!_pickingSides) {
      setState(() {
        _pickingSides = true;
        _query = '';
      });
      return;
    }
    final all = ref.read(recipesProvider).value ?? [];
    Navigator.pop(context, (
      main: _main!,
      sides: [...all.where((recipe) => _sides.contains(recipe.id))],
    ));
  }

  Widget _row(Recipe recipe) {
    final colors = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
    );
    if (_pickingSides) {
      final selected = _sides.contains(recipe.id);
      return CheckboxListTile(
        title: Text(recipe.name),
        value: selected,
        selected: selected,
        selectedTileColor: colors.primaryContainer,
        onChanged: (_) => setState(
          () => selected ? _sides.remove(recipe.id) : _sides.add(recipe.id),
        ),
        controlAffinity: ListTileControlAffinity.leading,
        shape: shape,
      );
    }
    final selected = _main?.id == recipe.id;
    return ListTile(
      title: Text(recipe.name),
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: selected ? colors.primary : null,
      ),
      selected: selected,
      selectedTileColor: colors.primaryContainer,
      onTap: () => setState(() => _main = recipe),
      shape: shape,
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_pickingSides ? 'Select Sides' : 'Select Main Dish'),
    content: SizedBox(
      width: double.maxFinite,
      child: ref
          .watch(recipesProvider)
          .view(
            (recipes) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search...',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) =>
                      setState(() => _query = value.toLowerCase()),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final recipe in recipes)
                        if (recipe.name.toLowerCase().contains(_query) &&
                            !(_pickingSides && recipe.id == _main?.id))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: _row(recipe),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      if (_pickingSides)
        TextButton(
          onPressed: () => setState(() => _pickingSides = false),
          child: const Text('Back'),
        ),
      FilledButton(
        onPressed: _main == null ? null : _continue,
        child: Text(_pickingSides ? 'Add Meals' : 'Next'),
      ),
    ],
  );
}
