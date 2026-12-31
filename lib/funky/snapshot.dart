import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../models/list_item.dart';
import '../pages/shopping_lists/shopping_list_tile.dart';
import 'funky_parts.dart';
import 'groceries.dart';

/// A piece of text as it appears on screen.
class TextShot {
  final Rect rect;
  final TextPainter painter;

  /// Clockwise rotation, such as that of the arrow next to a category.
  final double angle;

  TextShot(this.rect, this.painter, this.angle);

  static TextShot? of(RenderParagraph paragraph, RenderBox stage) {
    if (paragraph.size.isEmpty) return null;
    final size = paragraph.size;
    final transform = paragraph.getTransformTo(stage);
    return TextShot(
      Rect.fromCenter(
        center: MatrixUtils.transformPoint(transform, size.center(Offset.zero)),
        width: size.width,
        height: size.height,
      ),
      TextPainter(
        text: paragraph.text,
        textAlign: paragraph.textAlign,
        textDirection: paragraph.textDirection,
        textScaler: paragraph.textScaler,
        maxLines: paragraph.maxLines,
        strutStyle: paragraph.strutStyle,
      )..layout(maxWidth: paragraph.size.width + .5),
      math.atan2(transform.entry(1, 0), transform.entry(0, 0)),
    );
  }

  /// The same text in another colour.
  late final TextPainter inInk = TextPainter(
    text: TextSpan(
      text: painter.text!.toPlainText(),
      style: (painter.text!.style ?? const TextStyle()).copyWith(
        color: inkText,
      ),
    ),
    textDirection: painter.textDirection,
    textScaler: painter.textScaler,
  )..layout(maxWidth: rect.width + .5);

  void dispose() => painter.dispose();
}

/// One list row, in either mode.
class TileShot {
  final ListItem item;

  /// The visible card, without the space around it.
  final Rect card;
  final Color cardColor;

  /// Colour of the checkbox and of the tick inside it.
  final Color boxColor;
  final Color tickColor;
  TextShot? name;
  TextShot? quantity;
  Rect? checkbox;
  Offset? grocery;
  Offset? handle;

  TileShot(this.item, this.card, ColorScheme colors)
    : cardColor = colors.surfaceContainerLow,
      boxColor = item.selected ? colors.primary : colors.onSurfaceVariant,
      tickColor = colors.onPrimary;

  /// Rows with the same group are on the same rails.
  (bool, String) get group => (item.selected, item.item.category);
}

/// Everything the animation needs to know about the list on screen, so that
/// the 3D scene starts and ends exactly on Flutter's own layout.
class ListSnapshot {
  final tiles = <TileShot>[];
  final texts = <TextShot>[];

  ListSnapshot(BuildContext list, RenderBox stage) {
    final colors = Theme.of(list).colorScheme;

    Rect rectOf(Element e) {
      final box = e.renderObject! as RenderBox;
      return box.localToGlobal(Offset.zero, ancestor: stage) & box.size;
    }

    void visit(Element e, TileShot? tile) {
      final Element(:widget, renderObject: object) = e;
      if (widget is ShoppingListTile) {
        // Rows far off screen take no part, however long the list is.
        final bounds = rectOf(e);
        if (bounds.bottom < -80 || bounds.top > stage.size.height + 80) return;
        final card = tileCardInsets.deflateRect(bounds);
        tiles.add(tile = TileShot(widget.listItem, card, colors));
      }
      // Rows of a collapsed category are laid out but not shown.
      if (widget is Offstage && widget.offstage) return;
      if (widget is Checkbox) {
        tile?.checkbox = rectOf(e);
        return;
      }
      if (widget is GroceryView) tile?.grocery = rectOf(e).center;
      if (widget is BrassHandle) tile?.handle = rectOf(e).center;
      if (e is RenderObjectElement && object is RenderParagraph) {
        final text = TextShot.of(object, stage);
        if (tile == null) {
          if (text != null) texts.add(text);
        } else if (object.text.toPlainText() == tile.item.item.name) {
          tile.name = text;
        } else {
          tile.quantity = text;
        }
        return;
      }
      e.visitChildElements((child) => visit(child, tile));
    }

    list.visitChildElements((child) => visit(child, null));
  }

  void dispose() {
    for (final text in texts) {
      text.dispose();
    }
    for (final tile in tiles) {
      tile.name?.dispose();
      tile.quantity?.dispose();
    }
  }

  /// Rows that are at least partly on screen, from top to bottom.
  Iterable<TileShot> visibleIn(Size size) =>
      tiles.where((t) => t.card.bottom > 60 && t.card.top < size.height);
}

/// Space between a [ShoppingListTile] and the card it draws.
const tileCardInsets = EdgeInsets.fromLTRB(12, 4, 12, 12);

/// A row before and after the change of mode.
class CardActor {
  final TileShot regular;
  final TileShot reorder;
  final Grocery grocery;

  CardActor(this.regular, this.reorder)
    : grocery = Grocery.forName(regular.item.item.name);
}
