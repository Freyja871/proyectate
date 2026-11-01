import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/criph_app.dart';
import 'core/config/supabase_config.dart';
import 'features/auth/data/nfc_access_controller.dart';
import 'features/auth/data/secure_session_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
    authOptions: FlutterAuthClientOptions(
      localStorage: NfcAccessController.supported
          ? SecureSessionStorage(SupabaseConfig.url)
          : null,
    ),
  );

  await NfcAccessController.instance.initialize();

  runApp(const CriphApp());
}
