import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../app/formatters/status_label.dart';

class LotListItem extends StatelessWidget {
  const LotListItem({required this.lot, super.key});

  final Map<String, Object?> lot;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final linked = lot['trolley_id'] != null;
    final number = lot['lot_number']?.toString() ?? '—';
    final location = lot['current_location_type']?.toString().trim() ?? '';
    return Card(
      color: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: AppTheme.listItemGap),
      shape: const RoundedRectangleBorder(borderRadius: AppTheme.radius),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.inventory_2_outlined,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    number,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Quantity: ${lot['quantity'] ?? '—'}', style: text.bodyMedium),
            const SizedBox(height: 4),
            Text(
              'Status: ${statusLabel(lot['status'])}',
              style: text.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Current location: ${location.isEmpty ? 'Not provided' : statusLabel(location)}',
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            if (linked && lot['trolley_code'] != null) ...[
              const SizedBox(height: 4),
              Text('Trolley: ${lot['trolley_code']}', style: text.bodyMedium),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              style: AppTheme.navyButtonStyle,
              onPressed: null,
              icon: Icon(linked ? Icons.link : Icons.add_link),
              label: Text(linked ? 'Trolley linked' : 'Link trolley'),
            ),
          ],
        ),
      ),
    );
  }
}
