import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/app.dart';
import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/cliente/dados/dados_demo_cliente.dart';
import 'package:app_mobile/cliente/dados/encomenda_nova.dart';
import 'package:app_mobile/cliente/nova_encomenda/rascunho_encomenda.dart';
import 'package:app_mobile/cliente/nova_encomenda/rascunho_trabalho.dart';

// Nova encomenda guardada antes de a câmara abrir: se o Android fechar a app,
// a encomenda reabre como estava.
void main() {
  // Uma imagem PNG de 1x1
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  );

  RascunhoEncomenda exemplo() {
    final coroa = RascunhoTrabalho()
      ..tipo = tiposTrabalhoDemo.first
      ..cor = 'A2'
      ..descricao = 'Margem em chanfro'
      ..dentes = [11, 21];
    coroa.ficheiros['/ficheiros/modelo.stl'] = Anexo(
      'modelo.stl',
      Uint8List.fromList([1, 2, 3]),
    );
    coroa.fotografias['/fotos/sorriso.png'] = Anexo('sorriso.png', png);
    return RascunhoEncomenda(
      clinicaId: 7,
      natureza: 'FISICO',
      medico: 'Dra. Sofia',
      identificacao: 'PAC-TESTE',
      idade: '42',
      sexo: 'F',
      proximaConsulta: DateTime(2027, 1, 5),
      passo: 2,
      trabalhos: [coroa, RascunhoTrabalho()],
      trabalhoAberto: 0,
    );
  }

  test('rascunho: o JSON e os anexos devolvem a encomenda como estava', () {
    final original = exemplo();
    // Como fica gravado: o JSON em texto e cada anexo num ficheiro
    final json = jsonDecode(jsonEncode(original.paraJson()));
    final copia = RascunhoEncomenda.deJson(json, original.bytesDosAnexos);

    expect(copia.clinicaId, 7);
    expect(copia.natureza, 'FISICO');
    expect(copia.medico, 'Dra. Sofia');
    expect(copia.identificacao, 'PAC-TESTE');
    expect(copia.idade, '42');
    expect(copia.sexo, 'F');
    expect(copia.proximaConsulta, DateTime(2027, 1, 5));
    expect(copia.passo, 2);
    expect(copia.trabalhoAberto, 0);
    expect(copia.trabalhos, hasLength(2));

    final coroa = copia.trabalhos.first;
    expect(coroa.tipo?.id, tiposTrabalhoDemo.first.id);
    expect(coroa.tipo?.nome, tiposTrabalhoDemo.first.nome);
    expect(coroa.cor, 'A2');
    expect(coroa.descricao, 'Margem em chanfro');
    expect(coroa.dentes, [11, 21]);
    expect(coroa.ficheiros['/ficheiros/modelo.stl']?.nome, 'modelo.stl');
    expect(coroa.ficheiros['/ficheiros/modelo.stl']?.bytes, [1, 2, 3]);
    expect(coroa.fotografias['/fotos/sorriso.png']?.nome, 'sorriso.png');
    expect(coroa.fotografias['/fotos/sorriso.png']?.bytes, png);

    final vazio = copia.trabalhos.last;
    expect(vazio.tipo, isNull);
    expect(vazio.dentes, isEmpty);
    expect(vazio.ficheiros, isEmpty);
    expect(vazio.fotografias, isEmpty);
  });

  test('rascunho: cada anexo tem o seu ficheiro', () {
    expect(exemplo().bytesDosAnexos.keys, ['anexo_0', 'anexo_1']);
  });

  test('rascunho: fora do Android não se grava nada', () async {
    expect(RascunhoEncomenda.disponivel, isFalse);
    await exemplo().guardar();
    expect(await RascunhoEncomenda.retomar(clinicaId: 7), isNull);
    expect(await RascunhoEncomenda.fotografiasPerdidas(), isEmpty);
  });

  testWidgets('nova encomenda: reabre com o rascunho, sem avisos', (
    tester,
  ) async {
    Sessao.atual = null;
    rotas.go(Rotas.login);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await tester.enterText(find.byType(TextFormField).at(0), 'clinica');
    await tester.enterText(find.byType(TextFormField).at(1), '123');
    await tester.tap(find.text('Entrar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    rotas.push(Rotas.novaEncomenda, extra: exemplo());
    await tester.pumpAndSettle();

    // Abre no passo onde estava, com o trabalho preenchido
    expect(find.text('PASSO 2 DE 2'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Coroa'), findsWidgets);
    expect(find.text('modelo.stl'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget); // a fotografia em miniatura
    expect(find.textContaining('2 trabalhos'), findsOneWidget);

    // O passo 1 também ficou como estava
    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();
    expect(find.text('PASSO 1 DE 2'), findsOneWidget);
    expect(find.text('Dra. Sofia'), findsOneWidget);
    expect(find.text('PAC-TESTE'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
  });
}
