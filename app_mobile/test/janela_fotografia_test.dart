import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'package:app_mobile/colaborador/dados/dados_demo_colaborador.dart';
import 'package:app_mobile/colaborador/dados/rascunho_fotografia.dart';
import 'package:app_mobile/colaborador/dados/registo_etapa.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/janela_fotografia.dart';

// Janela "Adicionar Fotografia" do colaborador. O image_picker é simulado
// pelo seu canal.
void main() {
  const canal = MethodChannel('plugins.flutter.io/image_picker');
  final momento = DateTime.fromMillisecondsSinceEpoch(1765280000000);
  // Uma imagem PNG de 1x1
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  );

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

  test('o rascunho da fotografia guarda quem, o trabalho e onde estava', () {
    const rascunho = RascunhoFotografia(
      utilizadorId: 2,
      trabalhoId: 21,
      emOsMeus: true,
      descricao: 'Bolha junto ao 15.',
    );
    final lido = RascunhoFotografia.deJson(
      jsonDecode(jsonEncode(rascunho.paraJson())) as Map<String, dynamic>,
    );
    expect(lido.utilizadorId, 2);
    expect(lido.trabalhoId, 21);
    expect(lido.emOsMeus, isTrue);
    expect(lido.descricao, 'Bolha junto ao 15.');
    // Um rascunho guardado antes de haver nota também se lê.
    final antigo = RascunhoFotografia.deJson({
      'utilizador_id': 2,
      'trabalho_id': 21,
      'em_os_meus': false,
    });
    expect(antigo.descricao, '');
    // Fora do Android não se guarda nada: a câmara abre como sempre.
    expect(RascunhoFotografia.disponivel, isFalse);
  });

  testWidgets('reaberta com a fotografia tirada antes de a app fechar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: JanelaFotografia(
            trabalho: trabalhosDemo.first,
            emOsMeus: true,
            fotografia: XFile.fromData(png, name: 'scaled_foto.jpg'),
            descricao: 'Bolha junto ao 15.',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // A fotografia e a nota que já estava escrita aparecem; já se pode guardar.
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Bolha junto ao 15.'), findsOneWidget);
    final guardar = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Guardar'),
    );
    expect(guardar.onPressed, isNotNull);
  });

  testWidgets('sem nota não se guarda; com nota, vai com a fotografia', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final trabalho = trabalhosDemo.first;
    final notasAntes = List.of(notasDemo);
    addTearDown(() {
      notasDemo
        ..clear()
        ..addAll(notasAntes);
      fotografiasDemo.clear();
      bytesDemo.clear();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => mostrarJanelaFotografia(
                context,
                trabalho,
                fotografia: XFile.fromData(png, name: 'scaled_foto.jpg'),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(
      find.text('Escreva uma nota a descrever a fotografia.'),
      findsOneWidget,
    );
    expect(fotografiasDemo[trabalho.id], isNull); // nada foi enviado

    await tester.enterText(find.byType(TextFormField), 'Bolha junto ao 15.');
    await tester.tap(find.text('Guardar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Fotografia adicionada'), findsOneWidget);

    // A fotografia foi primeiro; a nota leva-a anexada e fica ligada à etapa.
    final fotografia = fotografiasDemo[trabalho.id]!.single;
    final nota = notasDemo.last;
    expect(nota.$1, trabalho.id);
    expect(
      nota.$2.conteudo,
      notaDaFotografia('Bolha junto ao 15.', fotografia.nome),
    );
    expect(nota.$2.etapaTrabalhoId, trabalho.etapaAtual!.id);
    expect(fotografia.comentarioId, nota.$2.id);
  });
}
