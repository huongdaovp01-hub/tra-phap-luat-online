import 'package:material_ui/material_ui.dart';

import '../models/domain.dart';

/// Thanh chip lọc theo lĩnh vực pháp luật (có mục "Tất cả").
class DomainFilterBar extends StatelessWidget {
  final List<LegalDomain> domains;
  final String? selectedDomainId;
  final ValueChanged<String?> onSelected;
  final EdgeInsetsGeometry padding;

  const DomainFilterBar({
    super.key,
    required this.domains,
    required this.selectedDomainId,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: domains.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            final selected = selectedDomainId == null;
            return FilterChip(
              label: const Text('Tất cả'),
              selected: selected,
              showCheckmark: false,
              selectedColor: scheme.primaryContainer,
              labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
              ),
              onSelected: (_) => onSelected(null),
            );
          }

          final domain = domains[index - 1];
          final selected = selectedDomainId == domain.id;
          return FilterChip(
            label: Text('${domain.icon} ${domain.name}'),
            selected: selected,
            showCheckmark: false,
            selectedColor: scheme.primaryContainer,
            labelStyle: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
            ),
            onSelected: (_) => onSelected(selected ? null : domain.id),
          );
        },
      ),
    );
  }
}
