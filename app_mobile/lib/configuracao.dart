import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

// A app usa a API publicada. Os testes usam demonstração, salvo DEMO=false explícito.
const urlApi = String.fromEnvironment(
  'URL_API',
  defaultValue: 'https://dentallab-3ldt.onrender.com/api/v1',
);
final bool usarDadosDemo = const bool.hasEnvironment('DEMO')
    ? const bool.fromEnvironment('DEMO')
    : !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
