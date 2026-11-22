import 'dart:io';

import 'package:path_provider/path_provider.dart';

class LogService {
  LogService._();

  static Future<String> saveLog(List<String> entries) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}${Platform.pathSeparator}fisher_variant11_log.txt');
    await file.writeAsString('${entries.join('\n')}\n', flush: true);
    return file.path;
  }
}
