import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class MobilePageFrame extends StatelessWidget {
  const MobilePageFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.background,
    child: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SizedBox.expand(child: child),
        ),
      ),
    ),
  );
}
