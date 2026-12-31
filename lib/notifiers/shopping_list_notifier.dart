import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/list_item.dart';
import '../providers/providers.dart';
import '../repositories/shopping_list_repository.dart';

class ShoppingListNotifier extends AsyncNotifier<List<ListItem>> {
  final List<String> _undoStack = [];
  final List<String> _redoStack = [];

  @override
  Future<List<ListItem>> build() async {
    final listId = ref.watch(activeShoppingListIdProvider);

    // Another list was opened, so there is nothing left to undo.
    _undoStack.clear();
    _redoStack.clear();
    Future.microtask(_updateStackProviders);

    return ref.read(shoppingRepositoryProvider).getList(listId);
  }

  void _updateStackProviders() {
    ref.read(shoppingListUndoProvider.notifier).state = _undoStack.isNotEmpty;
    ref.read(shoppingListRedoProvider.notifier).state = _redoStack.isNotEmpty;
  }

  /// Makes a change and loads the list again.
  Future<void> _change(
    Future<void> Function(ShoppingRepository repository, String listId) change,
  ) async {
    final listId = ref.read(activeShoppingListIdProvider);
    final repository = ref.read(shoppingRepositoryProvider);
    state = await AsyncValue.guard(() async {
      await change(repository, listId);
      return repository.getList(listId);
    });
  }

  Future<void> addManualItem({
    required String name,
    required double quantity,
    required String units,
    String? category,
  }) => _change(
    (repository, listId) => repository.addManualItem(
      shoppingListId: listId,
      name: name,
      quantity: quantity,
      units: units,
      category: category,
    ),
  );

  Future<void> toggleSelected(ListItem listItem) async {
    _undoStack.add(listItem.id);
    _redoStack.clear();
    await _toggle(listItem.id);
  }

  Future<void> undoLastToggle() => _moveLastToggle(_undoStack, _redoStack);

  Future<void> redoLastToggle() => _moveLastToggle(_redoStack, _undoStack);

  Future<void> _moveLastToggle(List<String> from, List<String> to) async {
    if (from.isEmpty) return;
    to.add(from.removeLast());
    await _toggle(to.last);
  }

  Future<void> _toggle(String id) async {
    _updateStackProviders();
    final items = state.value;
    if (items == null) return;
    final selected = !items.firstWhere((item) => item.id == id).selected;
    state = AsyncData([
      for (final item in items)
        item.id == id ? item.withSelected(selected) : item,
    ]);
    await ref.read(shoppingRepositoryProvider).updateSelected(id, selected);
  }

  Future<void> reorderItemsInCategory(
    List<ListItem> categoryItems,
    int oldIndex,
    int newIndex,
  ) async {
    if (oldIndex == newIndex) return;

    categoryItems.insert(newIndex, categoryItems.removeAt(oldIndex));
    // The items keep the same ordering values, handed out anew.
    final orderings = [for (final item in categoryItems) item.ordering]..sort();
    final repo = ref.read(shoppingRepositoryProvider);
    await repo.db.shoppingDao.updateAllOrderings([
      for (final (i, item) in categoryItems.indexed)
        (id: item.id, ordering: orderings[i]),
    ]);
    state = AsyncData(
      await repo.getList(ref.read(activeShoppingListIdProvider)),
    );
  }

  Future<void> updateManualItem({
    required String listItemId,
    required String itemId,
    required String name,
    required double quantity,
    required String units,
    required String category,
  }) => _change(
    (repository, _) => repository.updateManualItem(
      listItemId: listItemId,
      itemId: itemId,
      name: name,
      quantity: quantity,
      units: units,
      category: category,
    ),
  );
}
