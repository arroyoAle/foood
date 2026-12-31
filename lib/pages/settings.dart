import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../partials/drawer.dart';
import '../partials/top_bar.dart';
import '../providers/providers.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: const TopBarPartial(title: 'Settings'),
    drawer: const DrawerPartial(currentPage: 'settings_page'),
    body: ListView(
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.auto_awesome),
          title: const Text('Funky monkey mode'),
          subtitle: const Text(
            'Reordering a shopping list becomes a 3D spectacle. '
            'Tap the list to skip it.',
          ),
          value: ref.watch(funkyMonkeyModeProvider),
          onChanged: (enabled) =>
              ref.read(funkyMonkeyModeProvider.notifier).set(enabled),
        ),
      ],
    ),
  );
}
