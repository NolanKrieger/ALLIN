import 'package:flutter/material.dart';

class ResponsiveUtils {
  /// Returns a dialog width that won't overflow on small screens.
  /// Uses min(maxWidth, screenWidth * 0.92).
  static double dialogWidth(BuildContext context, {double maxWidth = 340}) {
    final screenWidth = MediaQuery.of(context).size.width;
    return maxWidth < screenWidth * 0.92 ? maxWidth : screenWidth * 0.92;
  }

  /// Returns horizontal action padding based on screen width.
  /// 24px on <360px, 32px on <400px, 40px otherwise.
  static double actionPadding(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    if (screenWidth < 360) return 24;
    if (screenWidth < 400) return 32;
    return 40;
  }
}
