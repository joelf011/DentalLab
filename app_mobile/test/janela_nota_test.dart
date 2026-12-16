import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'package:app_mobile/colaborador/dados/dados_demo_colaborador.dart';
import 'package:app_mobile/colaborador/dados/rascunho_fotografia.dart';
import 'package:app_mobile/colaborador/dados/registo_etapa.dart';
import 'package:app_mobile/colaborador/dados/trabalho.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/janela_nota.dart';

// Janela "Adicionar Nota" do colaborador: a nota é obrigatória e a fotografia
// é opcional. O image_picker é simulado pelo seu canal.
void main() {
  const canal = MethodChannel('plugins.flutter.io/image_picker');
  final momento = DateTime.fromMillisecondsSinceEpoch(1765280000000);
  // Uma imagem PNG de 1x1
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  );

  // Abre a janela por cima de um ecrã, como na app (fecha-se ao guardar).
  Future<void> abrir(
    WidgetTester tester,
    Trabalho trabalho, {
    XFile? fotografia,
  }) async {
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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
              onPressed: () =>
                  mostrarJanelaNota(context, trabalho, fotografia: fotografia),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> guardar(WidgetTester tester) async {
    await tester.tap(find.text('Guardar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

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
        home: Scaffold(body: JanelaNota(trabalho: trabalhosDemo.first)),
      ),
    );
    await tester.tap(find.text('Câmara'));
    await tester.pumpAndSettle();

    final argumentos = pedido?.arguments as Map;
    expect(argumentos['source'], ImageSource.camera.index);
    expect(argumentos['maxWidth'], 1600);
    expect(argumentos['imageQuality'], 85);

    // Cancelou: continua sem fotografia, e pode-se guardar só a nota
    expect(find.byType(Image), findsNothing);
    final botaoGuardar = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Guardar'),
    );
    expect(botaoGuardar.onPressed, isNotNull);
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
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: JanelaNota(
            trabalho: trabalhosDemo.first,
            emOsMeus: true,
            fotografia: XFile.fromData(png, name: 'scaled_foto.jpg'),
            descricao: 'Bolha junto ao 15.',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // A fotografia e a nota que já estava escrita aparecem.
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Bolha junto ao 15.'), findsOneWidget);
    expect(find.text('Remover fotografia'), findsOneWidget);
    expect(find.text('Câmara'), findsNothing);
  });

  testWidgets('só nota: vai sem fotografia', (tester) async {
    final trabalho = trabalhosDemo.first;
    final notasAntes = notasDemo.length;
    await abrir(tester, trabalho);
    expect(find.text('Adicionar Nota'), findsOneWidget);

    await guardar(tester);
    expect(find.text('Preencha este campo.'), findsOneWidget);
    expect(notasDemo.length, notasAntes);

    await tester.enterText(find.byType(TextFormField), 'Verificar a cor');
    await guardar(tester);
    expect(find.text('Nota adicionada'), findsOneWidget);
    final nota = notasDemo.last;
    expect(nota.$1, trabalho.id);
    expect(nota.$2.conteudo, 'Verificar a cor');
    expect(nota.$2.etapaTrabalhoId, isNull);
    expect(fotografiasDemo[trabalho.id], isNull);
  });

  testWidgets('fotografia sem nota não se guarda; com nota, vai anexada', (
    tester,
  ) async {
    final trabalho = trabalhosDemo.first;
    final notasAntes = notasDemo.length;
    await abrir(
      tester,
      trabalho,
      fotografia: XFile.fromData(png, name: 'scaled_foto.jpg'),
    );

    await guardar(tester);
    expect(
      find.text('Escreva uma nota a descrever a fotografia.'),
      findsOneWidget,
    );
    // Nada foi enviado: nem a fotografia, nem a nota.
    expect(fotografiasDemo[trabalho.id], isNull);
    expect(notasDemo.length, notasAntes);

    await tester.enterText(find.byType(TextFormField), 'Bolha junto ao 15.');
    await guardar(tester);
    expect(find.text('Nota adicionada'), findsOneWidget);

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

  testWidgets('remover a fotografia: vai só a nota', (tester) async {
    final trabalho = trabalhosDemo.first;
    await abrir(
      tester,
      trabalho,
      fotografia: XFile.fromData(png, name: 'scaled_foto.jpg'),
    );
    expect(find.byType(Image), findsOneWidget);

    await tester.tap(find.text('Remover fotografia'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    expect(find.text('Câmara'), findsOneWidget);
    expect(find.text('Galeria'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Afinal sem foto.');
    await guardar(tester);
    expect(find.text('Nota adicionada'), findsOneWidget);
    expect(notasDemo.last.$2.conteudo, 'Afinal sem foto.');
    expect(fotografiasDemo[trabalho.id], isNull);
  });
}
