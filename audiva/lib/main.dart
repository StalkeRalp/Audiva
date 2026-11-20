import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app/audiva_app.dart';
import 'features/social/data/supabase_social_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  const urlFromBuild = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: String.fromEnvironment('NEXT_PUBLIC_SUPABASE_URL'),
  );
  const keyFromBuild = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: String.fromEnvironment(
        'NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY',
        defaultValue: String.fromEnvironment('NEXT_PUBLIC_SUPABASE_ANON_KEY'),
      ),
    ),
  );
  var url = urlFromBuild;
  var publicKey = keyFromBuild;
  try {
    if (url.isEmpty || publicKey.isEmpty) {
      final bundled =
          jsonDecode(await rootBundle.loadString('assets/config/supabase.json'))
              as Map<String, dynamic>;
      url = url.isEmpty ? bundled['SUPABASE_URL'] as String? ?? '' : url;
      publicKey = publicKey.isEmpty
          ? bundled['SUPABASE_ANON_KEY'] as String? ?? ''
          : publicKey;
    }
    if (url.isEmpty || publicKey.isEmpty) {
      SupabaseMobile.error =
          'Clés publiques Supabase introuvables dans les variables de build et la configuration mobile.';
    } else {
      await Supabase.initialize(url: url, publishableKey: publicKey);
      SupabaseMobile.configured = true;
    }
  } catch (error) {
    SupabaseMobile.error = 'Initialisation Supabase impossible : $error';
  }
  runApp(const AudivaMobileApp());
}
