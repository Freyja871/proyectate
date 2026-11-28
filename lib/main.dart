import 'package:aprendiendo_flutter/app/bootstrap.dart';
import 'package:aprendiendo_flutter/app/criph_app.dart';

/// Unified desktop entry. Android releases retain their independent entrypoints.
Future<void> main() => startCriph(const CriphApp());
