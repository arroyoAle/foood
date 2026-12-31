import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../funky/funky_parts.dart';
import '../../funky/funky_scope.dart';
import '../../models/list_item.dart';
import '../../providers/providers.dart';
import '../dialogs/item_dialog.dart';

class ShoppingListTile extends ConsumerWidget {
  final ListItem listItem;
  final bool isReorderMode;
  final int index;

  const ShoppingListTile({
    super.key,
    required this.listItem,
    this.isReorderMode = false,
    required this.index,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (isReorderMode && FunkyScope.maybeOf(context) != null) {
      return FunkyReorderRow(listItem: listItem, index: index);
    }

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Card(
        child: InkWell(
          customBorder: shape,
          onLongPress: isReorderMode
              ? null
              : () => showDialog(
                  context: context,
                  builder: (_) => ItemDialog(listItem: listItem),
                ),
          child: Row(
            children: [
              Expanded(
                child: CheckboxListTile(
                  contentPadding: const EdgeInsets.fromLTRB(8, 0, 16, 0),
                  shape: shape,
                  value: listItem.selected,
                  onChanged: (_) => ref
                      .read(shoppingListProvider.notifier)
                      .toggleSelected(listItem),
                  title: Text(
                    listItem.item.name,
                    style: listItem.selected
                        ? const TextStyle(
                            decoration: TextDecoration.lineThrough,
                            color: Colors.grey,
                          )
                        : null,
                  ),
                  secondary: isReorderMode
                      ? null
                      : Text('${listItem.quantityToBuy} ${listItem.units}'),
                  controlAffinity: ListTileControlAffinity.leading,
                  enabled: !isReorderMode,
                ),
              ),
              if (isReorderMode)
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Icon(Icons.drag_handle),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
