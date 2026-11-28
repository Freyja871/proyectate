import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:aprendiendo_flutter/core/config/supabase_config.dart';
import 'package:aprendiendo_flutter/features/auth/data/secure_session_storage.dart';

Future<void> startCriph(Widget application) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
    authOptions: FlutterAuthClientOptions(
      localStorage:
          !kIsWeb &&
              (defaultTargetPlatform == TargetPlatform.android ||
                  defaultTargetPlatform == TargetPlatform.windows)
          ? SecureSessionStorage(SupabaseConfig.url)
          : null,
    ),
  );
  runApp(application);
}
