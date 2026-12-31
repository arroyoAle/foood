import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../funky/funky_stage.dart';
import '../../partials/common.dart';
import '../../providers/providers.dart';
import 'grouped_list.dart';
import '../dialogs/item_dialog.dart';

class ShoppingListScreen extends ConsumerStatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  ConsumerState<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends ConsumerState<ShoppingListScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  final _toBuyKey = GlobalKey();
  final _inCartKey = GlobalKey();
  bool _isSearching = false;

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _search(String query) =>
      ref.read(itemSearchQueryProvider.notifier).state = query;

  void _toggleSearch() {
    if (_isSearching) {
      _searchController.clear();
      _search('');
    }
    setState(() => _isSearching = !_isSearching);
  }

  void _jumpTo(GlobalKey key) {
    final context = key.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
    );
  }

  Widget _button(IconData icon, String? tooltip, VoidCallback? onPressed) =>
      IconButton(icon: Icon(icon), onPressed: onPressed, tooltip: tooltip);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final listAsync = ref.watch(filteredShoppingListProvider);
    final reorder = ref.watch(isReorderModeProvider);
    final funky = ref.watch(funkyMonkeyModeProvider);
    final notifier = ref.read(shoppingListProvider.notifier);

    void toggleReorderMode() =>
        ref.read(isReorderModeProvider.notifier).state = !reorder;

    final page = Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search items...',
                  border: InputBorder.none,
                ),
                onChanged: _search,
              )
            : funky
            ? const FunkyTitle(
                regular: 'Shopping List',
                reorder: 'Reorder Items',
              )
            : const Text('Shopping List'),
        backgroundColor: colors.inversePrimary,
        actions: [
          _button(
            Icons.undo,
            'Undo',
            ref.watch(shoppingListUndoProvider)
                ? notifier.undoLastToggle
                : null,
          ),
          _button(
            Icons.redo,
            'Redo',
            ref.watch(shoppingListRedoProvider)
                ? notifier.redoLastToggle
                : null,
          ),
          _button(
            _isSearching ? Icons.close : Icons.search,
            null,
            _toggleSearch,
          ),
        ],
      ),
      body: FunkyList(
        child: listAsync.view(
          (items) => items.isEmpty
              ? const Center(child: Text('No items yet'))
              : GroupedList(
                  items: items,
                  scrollController: _scrollController,
                  toBuyKey: _toBuyKey,
                  inCartKey: _inCartKey,
                  isReorderMode: reorder,
                ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                _button(
                  Icons.arrow_upward,
                  'Jump to To Buy',
                  () => _jumpTo(_toBuyKey),
                ),
                _button(
                  Icons.arrow_downward,
                  'Jump to In Cart',
                  () => _jumpTo(_inCartKey),
                ),
                const VerticalDivider(
                  width: 20,
                  thickness: 1,
                  indent: 12,
                  endIndent: 12,
                ),
                if (funky)
                  FunkyModeButton(
                    reorderMode: reorder,
                    onPressed: toggleReorderMode,
                  )
                else
                  IconButton(
                    icon: Icon(reorder ? Icons.check : Icons.swap_vert),
                    onPressed: toggleReorderMode,
                    color: reorder ? colors.primary : null,
                    tooltip: reorder ? 'Done Reordering' : 'Reorder Items',
                  ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          FloatingActionButton(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => const ItemDialog(),
            ),
            child: const Icon(Icons.add),
          ),
        ],
      ),
    );

    return funky ? FunkyStage(reorderMode: reorder, child: page) : page;
  }
}
