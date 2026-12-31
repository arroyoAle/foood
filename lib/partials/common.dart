import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../pages/recipe.dart';
import '../pages/shopping_lists/shopping_list_screen.dart';
import '../providers/providers.dart';

extension AsyncView<T> on AsyncValue<T> {
  /// Shows [data], or a spinner or an error message until there is any.
  Widget view(Widget Function(T data) data) => when(
    data: data,
    loading: () => const Center(child: CircularProgressIndicator()),
    error: (error, _) => Center(child: Text('Error: $error')),
  );
}

void openList(BuildContext context, WidgetRef ref, String id) {
  ref.read(activeShoppingListIdProvider.notifier).state = id;
  _open(context, const ShoppingListScreen());
}

void openRecipe(BuildContext context, WidgetRef ref, String id) {
  ref.read(activeRecipeIdProvider.notifier).state = id;
  _open(context, const RecipePage());
}

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

InputDecoration outlined(String label) =>
    InputDecoration(labelText: label, border: const OutlineInputBorder());

List<DropdownMenuItem<String>> menuItems(List<String> values) => [
  for (final value in values)
    DropdownMenuItem(value: value, child: Text(value)),
];

/// A dialog with a cancel button and one that confirms.
class FormDialog extends StatelessWidget {
  final String title;
  final String confirm;
  final VoidCallback onConfirm;
  final List<Widget> children;

  const FormDialog({
    super.key,
    required this.title,
    required this.confirm,
    required this.onConfirm,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: onConfirm, child: Text(confirm)),
    ],
  );
}

/// Asks for a [text]. The dialog stays open if it is empty or [submit] fails.
void showTextDialog(
  BuildContext context, {
  required String title,
  required String confirm,
  required InputDecoration decoration,
  required Future<void> Function(String text) submit,
  String? text,
  int maxLines = 1,
}) {
  final controller = TextEditingController(text: text);
  showDialog(
    context: context,
    builder: (context) => FormDialog(
      title: title,
      confirm: confirm,
      onConfirm: () async {
        final text = controller.text.trim();
        if (text.isEmpty) return;
        try {
          await submit(text);
          if (context.mounted) Navigator.pop(context);
        } catch (e) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('$e')));
        }
      },
      children: [
        // Room for the label, which would be cut off otherwise.
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          autofocus: true,
          decoration: decoration,
          maxLines: maxLines,
        ),
      ],
    ),
  );
}
