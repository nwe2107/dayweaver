import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase is required for auth + Firestore in this MVP.
  await Firebase.initializeApp();

  runApp(const ProviderScope(child: DayWeaverApp()));
}
