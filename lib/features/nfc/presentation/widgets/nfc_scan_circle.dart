import 'package:flutter/material.dart';

class NfcScanCircle extends StatefulWidget {
  const NfcScanCircle({
    super.key,
    required this.onPressed,
    this.active = false,
    this.complete = false,
    this.loginMode = false,
  });
  final VoidCallback? onPressed;
  final bool active, complete, loginMode;
  @override
  State<NfcScanCircle> createState() => _NfcScanCircleState();
}

class _NfcScanCircleState extends State<NfcScanCircle>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  void _updateAnimation() {
    if (widget.active && !MediaQuery.disableAnimationsOf(context)) {
      _animation.repeat();
    } else {
      _animation.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateAnimation();
  }

  @override
  void didUpdateWidget(covariant NfcScanCircle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _updateAnimation();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disabledAnimation = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      enabled: widget.onPressed != null,
      label: widget.complete
          ? 'Tarjeta vinculada'
          : widget.active
          ? 'Lectura NFC en curso'
          : widget.loginMode
          ? 'Iniciar con NFC'
          : 'Vincular mi tarjeta NFC',
      child: SizedBox(
        width: 260,
        height: 260,
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, _) {
            final progress = disabledAnimation || !widget.active
                ? 0.0
                : _animation.value;
            final color = widget.complete
                ? const Color(0xFF0A806B)
                : widget.loginMode
                ? const Color(0xFF7439C5)
                : const Color(0xFF235ED2);
            return Stack(
              alignment: Alignment.center,
              children: [
                for (final offset in [0.0, 0.5])
                  Transform.scale(
                    scale: 1 + (progress + offset) % 1 * .28,
                    child: Container(
                      width: 215,
                      height: 215,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: color.withValues(
                            alpha: widget.active
                                ? .24 * (1 - (progress + offset) % 1)
                                : .10,
                          ),
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: .07),
                  ),
                ),
                Material(
                  shape: const CircleBorder(),
                  elevation: widget.active ? 10 : 4,
                  shadowColor: color.withValues(alpha: .3),
                  child: Ink(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: widget.complete
                            ? const [Color(0xFF19A58A), Color(0xFF08735E)]
                            : widget.loginMode
                            ? const [Color(0xFFA567EF), Color(0xFF5726A1)]
                            : const [Color(0xFF427BEE), Color(0xFF1745AC)],
                      ),
                    ),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: widget.onPressed,
                      child: SizedBox(
                        width: 168,
                        height: 168,
                        child: Icon(
                          widget.complete
                              ? Icons.check_rounded
                              : Icons.nfc_rounded,
                          size: 70,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
