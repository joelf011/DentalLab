import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

// Configuração geral da app.

// Endereço da API, já com o /api/v1.
// Por omissão é a API online (Render), ligada à BD do Supabase: a app usa os dados reais,
// mesmo em debug, sem ser preciso correr o backend no PC.
// O primeiro pedido depois de a API estar parada pode demorar cerca de um minuto (plano gratuito do Render).
// Para usar a API do próprio PC (npm run dev na pasta backend): flutter run --dart-define=URL_API=<endereço>
//   - Chrome, Windows ou simulador iOS no mesmo PC: http://localhost:3000/api/v1
//   - emulador Android: http://10.0.2.2:3000/api/v1 ("localhost" seria o próprio emulador)
//   - telemóvel real: http://<IP do PC>:3000/api/v1, com o telemóvel na mesma rede Wi-Fi
//     (o IP aparece no terminal da API, ao arrancar)
const urlApi = String.fromEnvironment(
  'URL_API',
  defaultValue: 'https://dentallab-3ldt.onrender.com/api/v1',
);

// true  = a app usa os dados de demonstração (pastas dados/);
// false = a app faz os pedidos à API com o package http.
// A correr (flutter run), usa a API. Nos testes (flutter test), usa os dados de
// demonstração, para os testes não dependerem da internet nem da BD.
// Para ver a app com os dados de demonstração: flutter run --dart-define=DEMO=true
// Para um teste usar a API: flutter test --dart-define=DEMO=false
final bool usarDadosDemo = const bool.hasEnvironment('DEMO')
    ? const bool.fromEnvironment('DEMO')
    : _emTeste();

// O flutter test põe a variável de ambiente FLUTTER_TEST (na web não há variáveis de ambiente).
bool _emTeste() => !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
