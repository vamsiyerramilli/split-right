import 'package:flutter/material.dart';
import '../theme/theme.dart';

Future<T?> showV2BottomSheet<T>({
  required BuildContext context,
  required Widget Function(BuildContext) builder,
  double heightFraction = 0.5,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final height =
          MediaQuery.of(ctx).size.height * heightFraction;
      return ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
        child: Container(
          height: height,
          color: Theme.of(ctx).brightness == Brightness.dark
              ? AppColors.darkSurfaceElevated
              : AppColors.surfaceElevated,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).brightness == Brightness.dark
                        ? AppColors.darkBorder
                        : AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Expanded(child: builder(ctx)),
            ],
          ),
        ),
      );
    },
  );
}
