import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../funky/funky_parts.dart';
import '../../funky/funky_scope.dart';
import '../../funky/funky_stage.dart';
import '../../models/list_item.dart';
import '../../providers/providers.dart';
import 'shopping_list_tile.dart';

class GroupedList extends StatefulWidget {
  final List<ListItem> items;
  final ScrollController scrollController;
  final GlobalKey toBuyKey;
  final GlobalKey inCartKey;
  final bool isReorderMode;

  const GroupedList({
    super.key,
    required this.items,
    required this.scrollController,
    required this.toBuyKey,
    required this.inCartKey,
    required this.isReorderMode,
  });

  @override
  State<GroupedList> createState() => _GroupedListState();
}

class _GroupedListState extends State<GroupedList> {
  /// Category widgets from the last build. Flutter does not rebuild a widget
  /// that is still the same instance, so ticking an item stays fast.
  Map<Key, _CategoryExpansionTile> _tiles = {};

  @override
  Widget build(BuildContext context) {
    final previous = _tiles;
    _tiles = {};
    return SingleChildScrollView(
      controller: widget.scrollController,
      padding: const EdgeInsets.only(bottom: 100), // Space for floating toolbar
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ..._section('To Buy', widget.toBuyKey, false, previous),
          const Divider(),
          ..._section('In Cart', widget.inCartKey, true, previous),
        ],
      ),
    );
  }

  Iterable<Widget> _section(
    String title,
    GlobalKey key,
    bool selected,
    Map<Key, _CategoryExpansionTile> previous,
  ) sync* {
    yield Padding(
      key: key,
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
      ),
    );

    final categories = SplayTreeMap<String, List<ListItem>>();
    for (final item in widget.items) {
      if (item.selected == selected) {
        (categories[item.item.category] ??= []).add(item);
      }
    }
    if (categories.isEmpty) {
      yield Container(
        alignment: Alignment.center,
        padding: EdgeInsets.fromLTRB(0, 16, 0, selected ? 32 : 16),
        child: Text(selected ? 'No items in cart' : 'No items to buy'),
      );
    }
    for (final MapEntry(key: category, value: items) in categories.entries) {
      items.sort((a, b) => a.ordering.compareTo(b.ordering));
      final key = ValueKey((selected, category));
      final old = previous[key];
      yield _tiles[key] =
          old != null &&
              old.isReorderMode == widget.isReorderMode &&
              listEquals(old.categoryItems, items)
          ? old
          : _CategoryExpansionTile(
              key: key,
              category: category,
              categoryItems: items,
              isReorderMode: widget.isReorderMode,
            );
    }
  }
}

class _CategoryExpansionTile extends ConsumerStatefulWidget {
  final String category;
  final List<ListItem> categoryItems;
  final bool isReorderMode;

  const _CategoryExpansionTile({
    super.key,
    required this.category,
    required this.categoryItems,
    required this.isReorderMode,
  });

  @override
  ConsumerState<_CategoryExpansionTile> createState() =>
      _CategoryExpansionTileState();
}

class _CategoryExpansionTileState
    extends ConsumerState<_CategoryExpansionTile> {
  bool _isExpanded = true;

  /// Item tiles from earlier builds, reused while their inputs are unchanged.
  final Map<String, ShoppingListTile> _tiles = {};

  ShoppingListTile _buildTile(int index) {
    final item = widget.categoryItems[index];
    final old = _tiles[item.id];
    if (old != null &&
        identical(old.listItem, item) &&
        old.isReorderMode == widget.isReorderMode &&
        // The index only matters to the drag handle.
        (old.index == index || !widget.isReorderMode)) {
      return old;
    }
    return _tiles[item.id] = ShoppingListTile(
      key: ValueKey(item.id),
      listItem: item,
      isReorderMode: widget.isReorderMode,
      index: index,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final funky = FunkyScope.maybeOf(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return Card(
      color: colors.surface,
      elevation: 0,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: ExpansionTile(
        shape: shape,
        collapsedShape: shape,
        title: Text(
          _isExpanded
              ? widget.category
              : '${widget.category} (${widget.categoryItems.length})',
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(color: colors.primary),
        ),
        initiallyExpanded: true,
        onExpansionChanged: (expanded) =>
            setState(() => _isExpanded = expanded),
        children: [
          FunkyRails(
            visible: funky?.reorderMode ?? false,
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.categoryItems.length,
              buildDefaultDragHandles: false, // We use custom handle
              proxyDecorator: funky == null ? null : funkyDragDecorator,
              onReorderStart: (_) => funky?.stage.onDragging(true),
              onReorderEnd: (_) => funky?.stage.onDragging(false),
              itemBuilder: (context, index) => _buildTile(index),
              onReorderItem: (oldIndex, newIndex) => ref
                  .read(shoppingListProvider.notifier)
                  .reorderItemsInCategory(
                    widget.categoryItems,
                    oldIndex,
                    newIndex,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
