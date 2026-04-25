part of 'admin_shell.dart';

class _NoBarberSelected extends StatelessWidget {
  const _NoBarberSelected({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GlassCard(child: Text(label)),
    );
  }
}

class _AdminSidebar extends StatelessWidget {
  const _AdminSidebar({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<_AdminSection> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(
          right: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),
            ...List.generate(items.length, (index) {
              final item = items[index];
              final selected = index == selectedIndex;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: ListTile(
                  key: Key('${item.id}Tab'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  tileColor: selected ? AppTheme.gold.withValues(alpha: 0.14) : null,
                  leading: Icon(
                    item.icon,
                    color: selected ? AppTheme.gold : Colors.white70,
                  ),
                  title: Text(
                    item.label,
                    style: TextStyle(
                      color: selected ? AppTheme.gold : Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () => onSelected(index),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _AdminSection {
  const _AdminSection({
    required this.id,
    required this.label,
    required this.icon,
    required this.usesBarberContext,
  });

  final String id;
  final String label;
  final IconData icon;
  final bool usesBarberContext;
}

class _HourEditorData {
  _HourEditorData({
    required this.id,
    required String start,
    required String end,
    required String duration,
    required this.active,
  })  : startController = TextEditingController(text: start),
        endController = TextEditingController(text: end),
        durationController = TextEditingController(text: duration);

  final String? id;
  bool active;
  final TextEditingController startController;
  final TextEditingController endController;
  final TextEditingController durationController;

  void dispose() {
    startController.dispose();
    endController.dispose();
    durationController.dispose();
  }
}

DateTime _dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

String _weekdayLabel(BuildContext context, int day) {
  switch (day) {
    case 0:
      return context.l10n.get('sunday');
    case 1:
      return context.l10n.get('monday');
    case 2:
      return context.l10n.get('tuesday');
    case 3:
      return context.l10n.get('wednesday');
    case 4:
      return context.l10n.get('thursday');
    case 5:
      return context.l10n.get('friday');
    default:
      return context.l10n.get('saturday');
  }
}

String _statusText(BuildContext context, BookingStatus status) {
  switch (status) {
    case BookingStatus.pending:
      return context.l10n.get('pending');
    case BookingStatus.cancelled:
      return context.l10n.get('cancelled');
    case BookingStatus.confirmed:
      return context.l10n.get('confirmed');
  }
}

Color _statusColor(BookingStatus status) {
  switch (status) {
    case BookingStatus.pending:
      return AppTheme.info;
    case BookingStatus.cancelled:
      return AppTheme.danger;
    case BookingStatus.confirmed:
      return AppTheme.success;
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
