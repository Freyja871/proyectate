import 'dart:async';
import 'package:flutter/material.dart';
import 'package:aprendiendo_flutter/core/widgets/full_width_scroll.dart';
import 'package:aprendiendo_flutter/features/nfc/application/nfc_scan_controller.dart';
import 'package:aprendiendo_flutter/features/nfc/application/pc_access_watcher.dart';
import 'package:aprendiendo_flutter/features/nfc/data/android_nfc_reader.dart';
import 'package:aprendiendo_flutter/features/nfc/data/nfc_account_repository.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';
import 'package:aprendiendo_flutter/features/nfc/presentation/widgets/nfc_scan_circle.dart';

class NfcScanPage extends StatefulWidget {
  const NfcScanPage({
    super.key,
    required this.reader,
    required this.repository,
    required this.purpose,
    this.request,
    this.watcher,
    this.onUsePassword,
  });
  final NfcReader reader;
  final NfcAccountRepository repository;
  final NfcScanPurpose purpose;
  final PcAccessRequest? request;
  final PcAccessWatcher? watcher;
  final VoidCallback? onUsePassword;
  @override
  State<NfcScanPage> createState() => _NfcScanPageState();
}

class _NfcScanPageState extends State<NfcScanPage> with WidgetsBindingObserver {
  late final _scan = NfcScanController(
    reader: widget.reader,
    repository: widget.repository,
    purpose: widget.purpose,
    request: widget.request,
  );
  bool _returning = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scan.addListener(_changed);
    widget.watcher?.addListener(_requestChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scan.start();
    });
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    if (_scan.success &&
        widget.purpose == NfcScanPurpose.unlock &&
        !_returning) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scan.success) _leave(true);
      });
    }
    _requestChanged();
  }

  void _leave(bool success, {bool usePassword = false}) {
    if (_returning || ModalRoute.of(context)?.isCurrent != true) return;
    _returning = true;
    if (_scan.reading) unawaited(_scan.cancel());
    Navigator.pop(context, success);
    if (usePassword) widget.onUsePassword?.call();
  }

  void _requestChanged() {
    if (!mounted ||
        widget.request == null ||
        _scan.success ||
        _returning ||
        (_scan.busy && !_scan.reading)) {
      return;
    }
    if (widget.watcher?.request?.id != widget.request!.id) {
      _returning = true;
      unawaited(_scan.cancel());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.pop(context, false);
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_scan.cancel());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.watcher?.removeListener(_requestChanged);
    _scan.removeListener(_changed);
    _scan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final readBeforeSignIn = widget.purpose == NfcScanPurpose.readBeforeSignIn;
    final title = switch (widget.purpose) {
      NfcScanPurpose.readBeforeSignIn => 'Leer tarjeta NFC',
      NfcScanPurpose.link => 'Vincular NFC',
      NfcScanPurpose.unlock => 'Iniciar con NFC',
      NfcScanPurpose.approvePc => 'Autorizar mi PC',
    };
    final canLeave = !_scan.busy || _scan.reading || _returning;
    return PopScope(
      canPop: canLeave,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: FullWidthScroll(
          maxWidth: 450,
          centerVertically: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.purpose == NfcScanPurpose.link
                    ? 'Tu tarjeta, tu cuenta'
                    : 'Acerca tu tarjeta',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(switch (widget.purpose) {
                NfcScanPurpose.readBeforeSignIn =>
                  'Acerca tu tarjeta a la parte trasera del celular.',
                NfcScanPurpose.link =>
                  'Vincularemos esta tarjeta a tu cuenta de paciente.',
                NfcScanPurpose.approvePc =>
                  'Confirma que el código coincide con el de tu computadora.',
                NfcScanPurpose.unlock =>
                  'Comprobaremos tu tarjeta para abrir el portal en este celular.',
              }, textAlign: TextAlign.center),
              if (widget.request != null) ...[
                const SizedBox(height: 16),
                SelectableText(
                  widget.request!.code,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                  ),
                ),
              ],
              NfcScanCircle(
                active: _scan.reading,
                complete: _scan.success,
                loginMode: widget.purpose != NfcScanPurpose.link,
                onPressed: _scan.busy || _scan.success ? null : _scan.start,
              ),
              Semantics(
                liveRegion: true,
                child: Text(_scan.message, textAlign: TextAlign.center),
              ),
              const SizedBox(height: 20),
              if (_scan.busy && !_scan.reading) const LinearProgressIndicator(),
              if (_scan.readyToApprove)
                FilledButton.icon(
                  onPressed: _scan.busy ? null : _scan.approvePc,
                  icon: const Icon(Icons.verified_user_outlined),
                  label: const Text('Los códigos coinciden: autorizar acceso'),
                ),
              if (_scan.success && !readBeforeSignIn)
                FilledButton(
                  onPressed: () => _leave(true),
                  child: const Text('Continuar'),
                ),
              if (!_scan.busy && !_scan.success && !_scan.readyToApprove)
                FilledButton(
                  onPressed: _scan.start,
                  child: const Text('Volver a intentar'),
                ),
              if (_scan.availability?.available == true &&
                  _scan.availability?.enabled == false)
                TextButton.icon(
                  onPressed: widget.reader.openSettings,
                  icon: const Icon(Icons.settings_outlined),
                  label: const Text('Activar NFC'),
                ),
              if (widget.onUsePassword != null)
                OutlinedButton.icon(
                  onPressed: canLeave
                      ? () => _leave(false, usePassword: true)
                      : null,
                  icon: const Icon(Icons.mail_outline),
                  label: const Text('Iniciar sesión con correo y contraseña'),
                ),
              if (!_scan.success || readBeforeSignIn)
                TextButton(
                  onPressed: canLeave ? () => _leave(false) : null,
                  child: const Text('Cancelar'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
