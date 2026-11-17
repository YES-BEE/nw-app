import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/l10n/generated/app_localizations.dart';

class TestApp extends StatelessWidget {
  const TestApp({this.home, this.builder, this.theme, super.key});
  final Widget? home;
  final TransitionBuilder? builder;
  final ThemeData? theme;
  @override
  Widget build(BuildContext context) => MaterialApp(
    home: home,
    builder: builder,
    theme: theme,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
  );
}
