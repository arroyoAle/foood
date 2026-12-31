import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/recipe_ingredient.dart';
import '../../partials/common.dart';
import '../../providers/providers.dart';

class IngredientDialog extends ConsumerStatefulWidget {
  final RecipeIngredient? ingredient;

  const IngredientDialog({super.key, this.ingredient});

  @override
  ConsumerState<IngredientDialog> createState() => _IngredientDialogState();
}

class _IngredientDialogState extends ConsumerState<IngredientDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _quantity = TextEditingController(
    text: '${widget.ingredient?.quantity ?? 1.0}',
  );
  late final _unit = TextEditingController(text: widget.ingredient?.units);
  late String? _itemId = widget.ingredient?.itemId;

  @override
  void dispose() {
    _quantity.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final notifier = ref.read(recipesProvider.notifier);
    final quantity = double.parse(_quantity.text);
    final old = widget.ingredient;
    await (old == null
        ? notifier.addIngredient(
            ref.read(activeRecipeIdProvider),
            ref.read(itemsProvider).value!.firstWhere((i) => i.id == _itemId),
            quantity,
            _unit.text,
          )
        : notifier.updateIngredient(
            ingredientId: old.id,
            itemId: _itemId!,
            quantity: quantity,
            units: _unit.text,
          ));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => ref.watch(itemsProvider).view((items) {
    final adding = widget.ingredient == null;
    return Form(
      key: _formKey,
      child: FormDialog(
        title: adding ? 'Add Ingredient' : 'Edit Ingredient',
        confirm: adding ? 'Add' : 'Save',
        onConfirm: _submit,
        children: [
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _itemId,
            decoration: outlined('Ingredient'),
            items: [
              for (final item in items)
                DropdownMenuItem(value: item.id, child: Text(item.name)),
            ],
            onChanged: (id) {
              _itemId = id;
              _unit.text = items.firstWhere((i) => i.id == id).defaultUnits;
            },
            validator: (id) =>
                id == null ? 'Please select an ingredient' : null,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _quantity,
                  decoration: outlined('Qty'),
                  keyboardType: TextInputType.number,
                  validator: (value) =>
                      double.tryParse(value!) == null ? 'Invalid' : null,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _unit,
                  decoration: outlined('Unit'),
                  validator: (value) => value!.isEmpty ? 'Required' : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  });
}
