import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';

ModalBottomSheetRoute<T> nfcSheetRoute<T>({
  required WidgetBuilder builder,
}) => ModalBottomSheetRoute<T>(
  builder: builder,
  isScrollControlled: true,
  useSafeArea: true,
  // Close/back can cancel reading; gestures must not interrupt a server write.
  isDismissible: false,
  enableDrag: false,
  showDragHandle: false,
  backgroundColor: AppColors.background,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  clipBehavior: Clip.antiAlias,
);
