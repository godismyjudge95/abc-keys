import 'package:flutter/widgets.dart';
import 'package:rive/rive.dart' as rive;

import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await rive.RiveNative.init();
  runApp(const AbcKeysApp());
}
