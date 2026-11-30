import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Kopfzeile mit Pfeilen, z. B. "‹ November 2026 ›".
class PeriodSwitcher extends StatelessWidget {
  const PeriodSwitcher({
    super.key,
    required this.label,
    required this.onPrev,
    required this.onNext,
    this.prevLabel = 'Zurück',
    this.nextLabel = 'Weiter',
  });

  final String label;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final String prevLabel;
  final String nextLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton.outlined(onPressed: onPrev, tooltip: prevLabel, icon: const Icon(Icons.chevron_left)),
        Expanded(
          child: Column(
            children: [
              Text(label, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
              Text('wischen zum Blättern', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        IconButton.outlined(onPressed: onNext, tooltip: nextLabel, icon: const Icon(Icons.chevron_right)),
      ],
    );
  }
}

/// Erkennt Wischen nach links oder rechts.
class SwipeArea extends StatelessWidget {
  const SwipeArea({super.key, required this.child, required this.onPrev, required this.onNext});

  final Widget child;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v < -250) onNext();
        if (v > 250) onPrev();
      },
      child: child,
    );
  }
}

/// Fortschrittsbalken mit runden Ecken.
class Bar extends StatelessWidget {
  const Bar({super.key, required this.value, required this.color, this.height = 10});

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1).toDouble(),
        minHeight: height,
        color: color,
        backgroundColor: AppColors.track,
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.children, this.title, this.padding = const EdgeInsets.all(16)});

  final String? title;
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  title!,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Großer Wert mit Beschriftung.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.color, this.big = false});

  final String label;
  final String value;
  final Color? color;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.bodyMedium?.copyWith(color: AppColors.muted)),
        Text(
          value,
          style: (big ? t.headlineMedium : t.titleLarge)?.copyWith(fontWeight: FontWeight.w700, color: color),
        ),
      ],
    );
  }
}

Future<bool> confirm(BuildContext context, String title, String text, {String yes = 'Ja', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.debt) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return r ?? false;
}

void toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
