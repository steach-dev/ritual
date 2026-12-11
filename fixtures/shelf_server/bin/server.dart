import 'dart:io';

import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_server/app.dart';

Future<void> main() async {
  final port = int.parse(Platform.environment['PORT'] ?? '8080');
  final server = await io.serve(
    buildHandler(),
    InternetAddress.loopbackIPv4,
    port,
  );
  print('Serving on http://${server.address.host}:${server.port}');
}
