import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/comum/tema/tema_app.dart';

// Configuração geral da aplicação: título, tema, língua e rotas.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Laboratório Catarina Domingos',
      debugShowCheckedModeBanner: false,
      theme: TemaApp.claro,
      // Os textos do próprio Flutter (por exemplo, o calendário) em português de Portugal.
      locale: const Locale('pt', 'PT'),
      supportedLocales: const [Locale('pt', 'PT')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: rotas,
      builder: (context, child) {
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            final focoAtual = FocusScope.of(context);
            if (!focoAtual.hasPrimaryFocus && focoAtual.focusedChild != null) {
              FocusManager.instance.primaryFocus?.unfocus();
            }
          },
          child: child,
        );
      },
    );
  }
}