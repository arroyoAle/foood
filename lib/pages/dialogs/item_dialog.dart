import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/list_item.dart';
import '../../partials/common.dart';
import '../../providers/providers.dart';

class ItemDialog extends ConsumerStatefulWidget {
  final ListItem? listItem;

  const ItemDialog({super.key, this.listItem});

  @override
  ConsumerState<ItemDialog> createState() => _ItemDialogState();
}

const _units = ['whole', 'g', 'kg', 'ml', 'l', 'tbsp', 'tsp', 'cup'];
const _categories = [
  'Uncategorised', 'Bathroom', 'Kitchen', 'Cleaning', 'Spices', 'Fruit', //
  'Vegetables', 'Staples', 'Half ready meals', 'Fridge', 'Freezer',
  'Packet mixes', 'Snacks',
];

class _ItemDialogState extends ConsumerState<ItemDialog> {
  late final _name = TextEditingController(text: widget.listItem?.item.name);
  late final _quantity = TextEditingController(
    text: widget.listItem?.quantityRequired.toString(),
  );
  late String _unit = widget.listItem?.units ?? _units.first;
  late String _category = widget.listItem?.item.category ?? _categories.first;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final quantity = double.tryParse(_quantity.text) ?? 1;
    final notifier = ref.read(shoppingListProvider.notifier);
    final old = widget.listItem;
    if (old == null) {
      notifier.addManualItem(
        name: name,
        quantity: quantity,
        units: _unit,
        category: _category,
      );
    } else {
      notifier.updateManualItem(
        listItemId: old.id,
        itemId: old.itemId,
        name: name,
        quantity: quantity,
        units: _unit,
        category: _category,
      );
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final adding = widget.listItem == null;
    return FormDialog(
      title: adding ? 'Add Item' : 'Edit Item',
      confirm: adding ? 'Add' : 'Save',
      onConfirm: _submit,
      children: [
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Item name'),
          textCapitalization: TextCapitalization.sentences,
          autofocus: true,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _quantity,
                decoration: const InputDecoration(labelText: 'Quantity'),
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _unit,
                decoration: const InputDecoration(labelText: 'Unit'),
                items: menuItems(_units),
                onChanged: (unit) => _unit = unit!,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _category,
          decoration: const InputDecoration(labelText: 'Category'),
          items: menuItems(_categories),
          onChanged: (category) => _category = category!,
        ),
      ],
    );
  }
}
