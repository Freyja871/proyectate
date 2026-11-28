import 'dart:math' as math;
import 'package:flutter/material.dart';

/// The scroll viewport covers the entire available surface, including margins.
class FullWidthScroll extends StatelessWidget {
  const FullWidthScroll({
    super.key,
    required this.child,
    this.maxWidth = 880,
    this.padding = const EdgeInsets.all(24),
    this.centerVertically = false,
  });
  final Widget child;
  final double maxWidth;
  final EdgeInsets padding;
  final bool centerVertically;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) => SingleChildScrollView(
      padding: padding,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: math.max(0, size.maxWidth - padding.horizontal),
          minHeight: size.hasBoundedHeight
              ? math.max(0, size.maxHeight - padding.vertical)
              : 0,
        ),
        child: Align(
          alignment: centerVertically ? Alignment.center : Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// Keeps content readable without narrowing the mouse wheel hit area.
class FullWidthListView extends StatelessWidget {
  const FullWidthListView({
    super.key,
    required this.children,
    this.maxWidth = 880,
    this.padding = const EdgeInsets.all(16),
    this.controller,
    this.scrollKey,
    this.physics,
  });
  final List<Widget> children;
  final double maxWidth;
  final EdgeInsets padding;
  final ScrollController? controller;
  final Key? scrollKey;
  final ScrollPhysics? physics;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final side = math.max(0.0, (size.maxWidth - maxWidth) / 2);
      return ListView(
        key: scrollKey,
        controller: controller,
        physics: physics,
        padding: padding.add(EdgeInsets.symmetric(horizontal: side)),
        children: children,
      );
    },
  );
}
