import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<File> _timestampFile() async {
  final directory = await getApplicationDocumentsDirectory();
  final root = Directory(p.join(directory.path, 'solaris'));
  await root.create(recursive: true);
  return File(p.join(root.path, 'last_market_tick.txt'));
}

Future<String?> readLastTickTimestamp() async {
  final file = await _timestampFile();
  return await file.exists() ? file.readAsString() : null;
}

Future<void> writeLastTickTimestamp(String value) async {
  final file = await _timestampFile();
  await file.writeAsString(value);
}
