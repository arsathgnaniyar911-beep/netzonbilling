import 'package:flutter/material.dart';
import '../theme/netzone_theme.dart';
import '../utils/format.dart';

class PaymentStatusBadge extends StatelessWidget {
  final String status; // 'paid' | 'partial' | 'unpaid' | 'voided'

  const PaymentStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    Color bg;
    Color fg;
    String label;

    switch (s) {
      case 'paid':
        bg = const Color(0xFFD1FAE5);
        fg = NetzoneColors.statusSuccess;
        label = 'Paid';
        break;
      case 'partial':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        label = 'Partial';
        break;
      case 'voided':
        bg = const Color(0xFFE2E8F0);
        fg = const Color(0xFF475569);
        label = 'Voided';
        break;
      default:
        bg = const Color(0xFFFEE2E2);
        fg = NetzoneColors.statusError;
        label = 'Unpaid';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color? accentColor;
  final VoidCallback? onTap;

  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    this.accentColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? NetzoneColors.navyPrimary;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: NetzoneColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 17, color: accent),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: NetzoneTheme.monoNum.copyWith(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: NetzoneColors.textMain,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: NetzoneColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: NetzoneColors.blueLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 28, color: NetzoneColors.navyPrimary),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: NetzoneColors.navyPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: NetzoneColors.textSecondary,
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: 14),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<String?> pickDateIsoDialog(
  BuildContext context, {
  required String initialIso,
  DateTime? firstDate,
  DateTime? lastDate,
}) async {
  DateTime initial = DateTime.now();
  if (BlueprintLimits.datePattern.hasMatch(initialIso)) {
    initial = DateTime.tryParse(initialIso) ?? DateTime.now();
  }
  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: firstDate ?? DateTime(2020),
    lastDate: lastDate ?? DateTime(2035),
    builder: (ctx, child) => Theme(
      data: Theme.of(ctx).copyWith(
        colorScheme: const ColorScheme.light(
          primary: NetzoneColors.navyPrimary,
          onPrimary: Colors.white,
          surface: Colors.white,
        ),
      ),
      child: child!,
    ),
  );
  if (picked == null) return null;
  final y = picked.year.toString().padLeft(4, '0');
  final m = picked.month.toString().padLeft(2, '0');
  final d = picked.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

Future<String?> pickMonthIsoDialog(
  BuildContext context, {
  required String initialMonth,
}) async {
  final now = DateTime.now();
  var selectedYear = now.year;
  var selectedMonth = now.month;
  if (BlueprintLimits.monthPattern.hasMatch(initialMonth)) {
    final parts = initialMonth.split('-');
    selectedYear = int.tryParse(parts[0]) ?? now.year;
    selectedMonth = int.tryParse(parts[1]) ?? now.month;
  }

  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              onPressed: () => setState(() => selectedYear--),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Text(
              '$selectedYear',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: NetzoneColors.navyPrimary,
              ),
            ),
            IconButton(
              onPressed: () => setState(() => selectedYear++),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        content: SizedBox(
          width: 280,
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 2.1,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: 12,
            itemBuilder: (_, idx) {
              final mNum = idx + 1;
              final isSelected = mNum == selectedMonth;
              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  final ym = '$selectedYear-${mNum.toString().padLeft(2, '0')}';
                  Navigator.of(ctx).pop(ym);
                },
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? NetzoneColors.navyPrimary
                        : NetzoneColors.bgLight,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected
                          ? NetzoneColors.navyPrimary
                          : NetzoneColors.borderSubtle,
                    ),
                  ),
                  child: Text(
                    months[idx],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.white : NetzoneColors.textMain,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
        ],
      ),
    ),
  );
}
