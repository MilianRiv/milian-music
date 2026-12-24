import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// Variable de entorno (null en la web, donde no existen).
String? env(String key) => kIsWeb ? null : Platform.environment[key];

/// Compilación web: demo pública con catálogo ficticio (ver demo_data.dart).
const webDemo = kIsWeb;
