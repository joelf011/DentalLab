import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/comum/widgets/widget_pagina_atualizavel.dart';

void main() {
  testWidgets('mostra uma mensagem se a atualização falhar', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PaginaAtualizavel(
            onRefresh: () async => throw Exception('Falha de rede'),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [Text('Conteúdo')],
            ),
          ),
        ),
      ),
    );

    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(
      find.text('Não foi possível atualizar. Tente novamente.'),
      findsOneWidget,
    );
  });
}
