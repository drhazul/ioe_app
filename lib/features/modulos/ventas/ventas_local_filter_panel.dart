import 'package:material_ui/material_ui.dart';

class VentasLocalFilterPanel extends StatelessWidget {
  const VentasLocalFilterPanel({
    super.key,
    required this.title,
    required this.description,
    required this.visible,
    required this.total,
    required this.searchController,
    required this.searchLabel,
    required this.onSearch,
    required this.onClear,
    this.searchHint,
    this.extraFilters = const [],
  });

  final String title;
  final String description;
  final int visible;
  final int total;
  final TextEditingController searchController;
  final String searchLabel;
  final String? searchHint;
  final ValueChanged<String> onSearch;
  final VoidCallback onClear;
  final List<Widget> extraFilters;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('Limpiar'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$description Se muestran $visible de $total.',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 300,
                child: TextField(
                  controller: searchController,
                  onChanged: onSearch,
                  decoration: InputDecoration(
                    labelText: searchLabel,
                    hintText: searchHint,
                    prefixIcon: const Icon(Icons.search),
                  ),
                ),
              ),
              ...extraFilters,
            ],
          ),
        ],
      ),
    ),
  );
}
