import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/widgets/full_width_scroll.dart';
import '../data/android_nfc_reader.dart';
import '../data/nfc_replacement_repository.dart';
import '../domain/nfc_models.dart';
import 'widgets/nfc_scan_circle.dart';

/// Both card values live only on this route. The server swaps them atomically.
class NfcReplacementPage extends StatefulWidget {
  const NfcReplacementPage({super.key, required this.reader});
  final NfcReader reader;
  @override
  State<NfcReplacementPage> createState() => _NfcReplacementPageState();
}

class _NfcReplacementPageState extends State<NfcReplacementPage>
    with WidgetsBindingObserver {
  final _email = TextEditingController();
  late final _repository = NfcReplacementRepository(Supabase.instance.client);
  Map<String, dynamic>? _request;
  String? _old, _next, _error;
  bool _busy = false, _confirmed = false, _complete = false;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void dispose() {
    _generation++;
    unawaited(widget.reader.cancel());
    WidgetsBinding.instance.removeObserver(this);
    _email.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !_confirmed) {
      _generation++;
      unawaited(widget.reader.cancel());
      if (mounted)
        setState(() {
          _old = null;
          _next = null;
          _busy = false;
        });
    }
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final request = await _repository.pending();
      if (mounted) setState(() => _request = request);
    } catch (e) {
      if (mounted) setState(() => _error = NfcReplacementRepository.message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scan() async {
    final email = Supabase.instance.client.auth.currentUser?.email;
    if (email == null ||
        _email.text.trim().toLowerCase() != email.toLowerCase()) {
      setState(() => _error = 'Escribe el correo de tu cuenta actual.');
      return;
    }
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final uid = await widget.reader.readOnce();
      if (!mounted || generation != _generation) return;
      if (_old == null) {
        final valid = await _repository.verify(uid);
        if (!mounted || generation != _generation) return;
        if (!valid)
          throw const NfcFailure(
            'La tarjeta anterior no corresponde a tu cuenta.',
          );
        setState(() => _old = uid);
      } else {
        if (uid == _old)
          throw const NfcFailure(
            'Retira la tarjeta anterior y acerca una diferente.',
          );
        setState(() => _next = uid);
      }
    } on NfcReadCancelled {
      /* The old card remains active. */
    } catch (e) {
      if (mounted && generation == _generation)
        setState(
          () => _error = e is NfcFailure
              ? e.message
              : NfcReplacementRepository.message(e),
        );
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _confirmed = true;
      _error = null;
    });
    try {
      await _repository.replace(_request!['id'] as String, _old!, _next!);
      if (mounted) setState(() => _complete = true);
    } catch (e) {
      if (mounted) setState(() => _error = NfcReplacementRepository.message(e));
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _confirmed = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_confirmed,
    child: Scaffold(
      appBar: AppBar(title: const Text('Cambiar tarjeta NFC')),
      body: FullWidthScroll(
        maxWidth: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _complete
                  ? 'Tu nueva tarjeta está lista'
                  : _old == null
                  ? 'Lee tu tarjeta anterior'
                  : _next == null
                  ? 'Ahora acerca la tarjeta nueva'
                  : 'Confirma el cambio',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (_request != null)
              NfcScanCircle(
                onPressed: _busy || _complete || _next != null ? null : _scan,
                active: _busy && !_confirmed,
                complete: _complete,
                loginMode: _old == null,
              ),
            const SizedBox(height: 24),
            if (!_complete)
              TextField(
                controller: _email,
                enabled: !_busy && _old == null,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Confirma tu correo',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
            const SizedBox(height: 16),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (_request == null && !_busy) ...[
              const Text(
                'Administración debe autorizar el cambio desde tu ficha. Luego vuelve a consultar aquí.',
              ),
              TextButton(
                onPressed: _load,
                child: const Text('Consultar autorización'),
              ),
            ],
            if (_request != null && !_complete) ...[
              const Text(
                'La autorización dura 10 minutos. Tu tarjeta anterior seguirá activa hasta confirmar la nueva.',
              ),
              const SizedBox(height: 16),
              if (_next != null)
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(_busy ? 'Guardando…' : 'Confirmar nueva tarjeta'),
                ),
              if (_next != null && !_busy)
                TextButton(
                  onPressed: () => setState(() => _next = null),
                  child: const Text('Leer otra tarjeta nueva'),
                ),
              if (_busy && !_confirmed)
                TextButton(
                  onPressed: () {
                    _generation++;
                    unawaited(widget.reader.cancel());
                    setState(() => _busy = false);
                  },
                  child: const Text('Cancelar lectura'),
                ),
            ],
            if (_complete)
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Listo'),
              ),
          ],
        ),
      ),
    ),
  );
}
