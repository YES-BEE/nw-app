import 'package:material_ui/material_ui.dart';

class LoadingButtonLabel extends StatelessWidget {
  const LoadingButtonLabel({
    required this.loading,
    required this.label,
    this.spinnerColor,
    super.key,
  });

  final bool loading;
  final String label;
  final Color? spinnerColor;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      if (loading) ...[
        SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color:
                spinnerColor ?? Theme.of(context).colorScheme.onSurfaceVariant,
            semanticsLabel: label,
          ),
        ),
        const SizedBox(width: 10),
      ],
      Flexible(child: Text(label, textAlign: TextAlign.center)),
    ],
  );
}
