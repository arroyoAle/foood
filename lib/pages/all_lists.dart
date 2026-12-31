import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../partials/common.dart';
import '../partials/drawer.dart';
import '../partials/top_bar.dart';
import '../providers/providers.dart';

class AllListsPage extends ConsumerWidget {
  const AllListsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void search(String query) =>
        ref.read(listSearchQueryProvider.notifier).state = query;

    return Scaffold(
      appBar: const TopBarPartial(title: 'Lists Home Page'),
      drawer: const DrawerPartial(currentPage: 'lists_page'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              onChanged: search,
              decoration: InputDecoration(
                hintText: 'Search lists...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: ref.watch(listSearchQueryProvider).isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => search(''),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          Expanded(
            child: ref
                .watch(filteredAllListsProvider)
                .view(
                  (lists) => lists.isEmpty
                      ? const Center(child: Text('No lists found.'))
                      : ListView(
                          children: [
                            for (final list in lists)
                              Card(
                                child: ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  title: Text(list.name),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => openList(context, ref, list.id),
                                ),
                              ),
                          ],
                        ),
                ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showTextDialog(
          context,
          title: 'New List',
          decoration: const InputDecoration(labelText: 'List name'),
          confirm: 'Create',
          submit: ref.read(allListsProvider.notifier).createList,
        ),
        tooltip: 'Create New List',
        child: const Icon(Icons.add),
      ),
    );
  }
}
