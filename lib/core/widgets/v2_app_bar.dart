import 'package:flutter/material.dart';
import '../theme/theme.dart';
import 'glass_container.dart';

class V2AppBar extends StatelessWidget implements PreferredSizeWidget {
  const V2AppBar({
    super.key,
    this.title,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
  });

  final Widget? title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  Widget _srLogo() {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.primary),
        borderRadius: BorderRadius.circular(6),
      ),
      alignment: Alignment.center,
      child: const Text(
        'SR',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: AppColors.primary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      title: title,
      leading: leading ?? (automaticallyImplyLeading ? null : _srLogo()),
      actions: actions,
      flexibleSpace: GlassContainer(
        borderRadius: 0,
        child: const SizedBox.expand(),
      ),
    );
  }
}
