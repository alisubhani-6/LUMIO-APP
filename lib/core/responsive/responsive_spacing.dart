import 'package:flutter/material.dart';

class ResponsiveSpacing {
  const ResponsiveSpacing._();

  static bool isCompactIOS(BuildContext context) =>
      Theme.of(context).platform == TargetPlatform.iOS &&
      MediaQuery.sizeOf(context).width < 600;

  static double section(BuildContext context, double spacing) =>
      isCompactIOS(context) ? spacing / 2 : spacing;

  static EdgeInsets pagePadding(BuildContext context, {double all = 24}) =>
      EdgeInsets.all(isCompactIOS(context) ? all / 2 : all);
}
