import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const accessibilityTextScales = [1.0, 1.25, 1.5, 2.0];

enum _ToolsView { closed, menu, accessibility }

/// A small edge tab that leaves the app bar actions available.
class AccessibilityTools extends StatefulWidget {
  const AccessibilityTools({
    super.key,
    required this.textScale,
    required this.highContrast,
    required this.onTextScaleChanged,
    required this.onContrastChanged,
    required this.child,
  });

  final double textScale;
  final bool highContrast;
  final ValueChanged<double> onTextScaleChanged;
  final ValueChanged<bool> onContrastChanged;
  final Widget child;

  @override
  State<AccessibilityTools> createState() => _AccessibilityToolsState();
}

class _AccessibilityToolsState extends State<AccessibilityTools> {
  final _tabFocus = FocusNode(debugLabel: 'Menú de ajustes');
  _ToolsView _view = _ToolsView.closed;

  bool get _isOpen => _view != _ToolsView.closed;

  @override
  void dispose() {
    _tabFocus.dispose();
    super.dispose();
  }

  void _close({bool focusTab = false}) {
    if (!_isOpen) return;
    setState(() => _view = _ToolsView.closed);
    if (focusTab) _tabFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final colors = Theme.of(context).colorScheme;
    final top = media.padding.top + kToolbarHeight + 4;
    final right = media.padding.right + 2;

    return LayoutBuilder(
      builder: (context, size) => Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          Positioned(
            top: top,
            right: right,
            child: TapRegion(
              onTapOutside: _isOpen ? (_) => _close() : null,
              child: CallbackShortcuts(
                bindings: {
                  if (_isOpen)
                    const SingleActivator(LogicalKeyboardKey.escape): () =>
                        _close(focusTab: true),
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_isOpen)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: math.max(
                              0,
                              math.min(
                                288,
                                size.maxWidth - right - media.padding.left - 60,
                              ),
                            ),
                            maxHeight: math.max(
                              0,
                              size.maxHeight -
                                  top -
                                  math.max(
                                    media.viewInsets.bottom,
                                    media.viewPadding.bottom,
                                  ) -
                                  8,
                            ),
                          ),
                          child: Material(
                            color: colors.surface,
                            elevation: 6,
                            borderRadius: BorderRadius.circular(12),
                            clipBehavior: Clip.antiAlias,
                            child: FocusScope(
                              key: ValueKey(_view),
                              autofocus: true,
                              child: _view == _ToolsView.menu
                                  ? IconButton(
                                      autofocus: true,
                                      tooltip: 'Accesibilidad',
                                      onPressed: () => setState(
                                        () => _view = _ToolsView.accessibility,
                                      ),
                                      icon: const Icon(Icons.accessibility_new),
                                    )
                                  : _settings(context),
                            ),
                          ),
                        ),
                      ),
                    Material(
                      type: MaterialType.transparency,
                      child: Tooltip(
                        message: _isOpen
                            ? 'Cerrar menú de ajustes'
                            : 'Abrir menú de ajustes',
                        child: Semantics(
                          button: true,
                          expanded: _isOpen,
                          child: InkWell(
                            focusNode: _tabFocus,
                            borderRadius: BorderRadius.circular(8),
                            onTap: _isOpen
                                ? () => _close(focusTab: true)
                                : () => setState(() => _view = _ToolsView.menu),
                            child: SizedBox.square(
                              dimension: 48,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: colors.secondaryContainer,
                                    border: Border.all(color: colors.outline),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: SizedBox(
                                    width: 23,
                                    height: 32,
                                    child: Icon(
                                      _isOpen
                                          ? Icons.chevron_right
                                          : Icons.chevron_left,
                                      size: 19,
                                      color: colors.onSecondaryContainer,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _settings(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Accesibilidad',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              autofocus: true,
              tooltip: 'Cerrar accesibilidad',
              onPressed: () => _close(focusTab: true),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        const Text('Tamaño del texto'),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final scale in accessibilityTextScales)
              ChoiceChip(
                label: Text(
                  scale == 1 ? 'Sistema' : '${(scale * 100).round()} %',
                ),
                selected: widget.textScale == scale,
                onSelected: (_) => widget.onTextScaleChanged(scale),
              ),
          ],
        ),
        SwitchListTile(
          title: const Text('Alto contraste'),
          contentPadding: const EdgeInsets.only(right: 8),
          value: widget.highContrast,
          onChanged: widget.onContrastChanged,
        ),
      ],
    ),
  );
}
