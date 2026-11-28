import 'package:flutter/material.dart';

/// Every pushed portal route belongs to its authenticated root page.
/// Replacing that page on lock/sign-out removes its dialogs and detail routes.
class MobileSessionNavigator extends StatelessWidget {
  const MobileSessionNavigator({
    super.key,
    required this.navigatorKey,
    required this.sessionKey,
    required this.child,
  });
  final GlobalKey<NavigatorState> navigatorKey;
  final String? sessionKey;
  final Widget child;

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<Object?>(
    onPopWithResult: (_) => navigatorKey.currentState!.pop(),
    child: Navigator(
      key: navigatorKey,
      pages: [
        MaterialPage<void>(
          key: ValueKey(sessionKey == null ? 'entry' : 'portal.$sessionKey'),
          child: child,
        ),
      ],
      onDidRemovePage: (_) {},
    ),
  );
}
