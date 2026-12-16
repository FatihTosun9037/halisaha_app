import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'notifications/chat_push.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ChatPush.prepare();
  runApp(const HalisahaApp());
}
