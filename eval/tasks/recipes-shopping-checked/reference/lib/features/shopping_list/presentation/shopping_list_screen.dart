import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/quantity.dart';
import '../../../core/widgets/empty_state.dart';
import '../application/shopping_list_notifier.dart';

class ShoppingListScreen extends ConsumerWidget {
  const ShoppingListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(shoppingListProvider);
    final notifier = ref.read(shoppingListProvider.notifier);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shopping list'),
        actions: [
          IconButton(
            tooltip: 'Clear checked',
            icon: const Icon(Icons.playlist_remove),
            onPressed: notifier.clearChecked,
          ),
          IconButton(
            tooltip: 'Clear',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: items.isEmpty ? null : notifier.clear,
          ),
        ],
      ),
      body: items.isEmpty
          ? const EmptyState(
              message: 'Nothing to buy.',
              icon: Icons.shopping_basket_outlined,
            )
          : ListView(
              children: [
                for (final item in items)
                  ListTile(
                    leading: Checkbox(
                      value: item.checked,
                      onChanged: (_) => notifier.toggle(item),
                    ),
                    title: Text(item.name),
                    subtitle: Text(
                      [
                        formatQuantity(item.quantity),
                        if (item.unit.isNotEmpty) item.unit,
                      ].join(' '),
                    ),
                    trailing: IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.close),
                      onPressed: () => notifier.remove(item),
                    ),
                  ),
              ],
            ),
    );
  }
}
