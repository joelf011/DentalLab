import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'package:app_mobile/colaborador/dados/dados_demo_colaborador.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/janela_fotografia.dart';

// Janela "Adicionar Fotografia" do colaborador. O image_picker é simulado
// pelo seu canal.
void main() {
  const canal = MethodChannel('plugins.flutter.io/image_picker');
  final momento = DateTime.fromMillisecondsSinceEpoch(1765280000000);

  test('o nome da fotografia é único e mantém a extensão', () {
    expect(
      nomeDaFotografia('IMG_20261209.JPG', momento),
      'foto_1765280000000.jpg',
    );
    expect(
      nomeDaFotografia('scaled_imagem.png', momento),
      'foto_1765280000000.png',
    );
    expect(nomeDaFotografia('imagem', momento), 'foto_1765280000000.jpg');
  });

  testWidgets('a câmara pede a fotografia reduzida e comprimida', (
    tester,
  ) async {
    MethodCall? pedido;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, (chamada) async {
          pedido = chamada;
          return null; // o colaborador cancelou
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(canal, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: JanelaFotografia(trabalho: trabalhosDemo.first)),
      ),
    );
    await tester.tap(find.text('Câmara'));
    await tester.pumpAndSettle();

    final argumentos = pedido?.arguments as Map;
    expect(argumentos['source'], ImageSource.camera.index);
    expect(argumentos['maxWidth'], 1600);
    expect(argumentos['imageQuality'], 85);

    // Cancelou: continua sem fotografia, e "Guardar" fica desligado
    final guardar = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Guardar'),
    );
    expect(guardar.onPressed, isNull);
  });
}
