import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'package:app_mobile/cliente/dados/encomenda_nova.dart';
import 'package:app_mobile/cliente/nova_encomenda/widget_zona_ficheiros.dart';

// Câmara na Nova encomenda (clínica): a fotografia tirada na hora junta-se às
// outras fotografias do trabalho. O image_picker é simulado pelo seu canal.
void main() {
  const canal = MethodChannel('plugins.flutter.io/image_picker');
  // Uma imagem PNG de 1x1
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  );
  Map<String, Anexo>? recebido;
  MethodCall? pedido;
  // Por ordem: 'sair' (antes de abrir), o método pedido ao image_picker e
  // 'voltar' (depois de fechar).
  final passos = <String>[];

  setUp(() {
    recebido = null;
    pedido = null;
    passos.clear();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, null);
  });

  void simularCamara(Object? Function() resposta) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, (chamada) async {
          pedido = chamada;
          passos.add(chamada.method);
          return resposta();
        });
  }

  Future<void> mostrar(
    WidgetTester tester, {
    bool fotografias = true,
    Map<String, Anexo> ficheiros = const {},
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZonaFicheiros(
            fotografias: fotografias,
            ficheiros: ficheiros,
            aoMudar: (novos) => recebido = novos,
            aoSairDaApp: () async => passos.add('sair'),
            aoVoltarAApp: () => passos.add('voltar'),
          ),
        ),
      ),
    );
  }

  testWidgets('as fotografias têm câmara e galeria; os STL não', (
    tester,
  ) async {
    await mostrar(tester);
    expect(find.text('Câmara'), findsOneWidget);
    expect(find.text('Galeria'), findsOneWidget);

    await mostrar(tester, fotografias: false);
    expect(find.text('Câmara'), findsNothing);
    expect(find.text('Galeria'), findsNothing);
  });

  testWidgets('a fotografia tirada junta-se às que já havia', (tester) async {
    // A câmara devolve o caminho de uma imagem guardada no telemóvel
    final tirada = await tester.runAsync(() async {
      final pasta = await Directory.systemTemp.createTemp('camara');
      final ficheiro = File('${pasta.path}/imagem.jpg');
      await ficheiro.writeAsBytes(png);
      return ficheiro;
    });
    addTearDown(() => tirada!.parent.deleteSync(recursive: true));
    simularCamara(() => tirada!.path);

    final galeria = Anexo('a.png', png);
    await mostrar(tester, ficheiros: {'/galeria/a.png': galeria});

    await tester.tap(find.text('Câmara'));
    // deixa a leitura da imagem acabar
    for (var i = 0; i < 20 && recebido == null; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }

    expect(pedido?.method, 'pickImage');
    final argumentos = pedido?.arguments as Map;
    expect(argumentos['source'], ImageSource.camera.index);
    expect(argumentos['imageQuality'], 85);
    // O rascunho é guardado antes de a câmara abrir e apagado depois
    expect(passos, ['sair', 'pickImage', 'voltar']);

    expect(recebido, isNotNull);
    expect(recebido!['/galeria/a.png'], same(galeria));
    final foto = recebido![tirada!.path];
    expect(foto?.nome, matches(RegExp(r'^foto_\d+\.jpg$')));
    expect(foto?.bytes, png);
  });

  testWidgets('cancelar a câmara não acrescenta nada', (tester) async {
    simularCamara(() => null);
    await mostrar(tester);

    await tester.tap(find.text('Câmara'));
    await tester.pumpAndSettle();

    expect(recebido, isNull);
    expect(passos, ['sair', 'pickImage', 'voltar']);
  });

  testWidgets('a galeria também guarda o rascunho antes de abrir', (
    tester,
  ) async {
    simularCamara(() => <String>[]);
    await mostrar(tester);

    await tester.tap(find.text('Galeria'));
    await tester.pumpAndSettle();

    expect(passos, ['sair', 'pickMultiImage', 'voltar']);
    expect(recebido, isNull);
  });

  testWidgets('sem autorização da câmara, avisa', (tester) async {
    simularCamara(() => throw PlatformException(code: 'camera_access_denied'));
    await mostrar(tester);

    await tester.tap(find.text('Câmara'));
    await tester.pumpAndSettle();

    expect(recebido, isNull);
    expect(
      find.textContaining('Sem autorização para usar a câmara'),
      findsOneWidget,
    );
  });

  testWidgets('as fotografias aparecem em miniatura, não pelo nome', (
    tester,
  ) async {
    await mostrar(
      tester,
      ficheiros: {'/fotos/foto.png': Anexo('foto.png', png)},
    );

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('foto.png'), findsNothing);
  });

  testWidgets('o × tira só essa fotografia e não abre a galeria', (
    tester,
  ) async {
    simularCamara(() => null);
    final b = Anexo('b.jpg', png);
    await mostrar(
      tester,
      ficheiros: {'/fotos/a.jpg': Anexo('a.jpg', png), '/fotos/b.jpg': b},
    );
    expect(find.byTooltip('Remover fotografia'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Remover fotografia').first);
    await tester.pumpAndSettle();

    expect(recebido, {'/fotos/b.jpg': b});
    expect(pedido, isNull); // o seletor de imagens não foi aberto
  });

  testWidgets('os ficheiros STL continuam a aparecer pelo nome', (
    tester,
  ) async {
    await mostrar(
      tester,
      fotografias: false,
      ficheiros: {'/ficheiros/modelo.stl': Anexo('modelo.stl', Uint8List(1))},
    );

    expect(find.text('modelo.stl'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });
}
