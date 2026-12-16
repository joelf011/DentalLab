import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/app.dart';
import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/colaborador/dados/dados_demo_colaborador.dart';
import 'package:app_mobile/colaborador/dados/ficheiro_trabalho.dart';
import 'package:app_mobile/colaborador/dados/nota_trabalho.dart';
import 'package:app_mobile/colaborador/dados/registo_etapa.dart';
import 'package:app_mobile/colaborador/dados/trabalho.dart';
import 'package:app_mobile/colaborador/trabalhos/widget_dados_etapa.dart';

// Testes de "Ver dados do trabalho" nos cartões de "Os Meus": etapa atual,
// anterior e seguinte, notas da etapa anterior, o que já foi registado nesta
// etapa e o botão Nota (com ou sem fotografia).
void main() {
  late List<(int, NotaTrabalho)> notasIniciais;
  // Uma imagem PNG de 1x1
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  );

  setUp(() {
    Sessao.atual = null;
    rotas.go(Rotas.login);
    notasIniciais = List.of(notasDemo);
  });

  tearDown(() {
    notasDemo
      ..clear()
      ..addAll(notasIniciais);
    fotografiasDemo.clear();
    bytesDemo.clear();
  });

  Future<void> entrar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await tester.enterText(find.byType(TextFormField).at(0), 'colaborador');
    await tester.enterText(find.byType(TextFormField).at(1), '123');
    await tester.tap(find.text('Entrar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  Future<void> abrirOsMeus(WidgetTester tester) async {
    await entrar(tester);
    await tester.tap(find.text('Os Meus'));
    await tester.pumpAndSettle();
  }

  // Duas etapas: a primeira concluída pelo Pedro e a segunda (atual) da Ana.
  final dia = DateTime(2026, 12, 10);
  Trabalho trabalho({DateTime? inicioDaAtual}) {
    return Trabalho(
      id: 99,
      ordemTrabalhoId: 9,
      tipoTrabalho: 'Coroa',
      natureza: 'FISICO',
      cliente: 'Clínica de Teste',
      estadoOrdem: 'Em processamento',
      etapas: [
        EtapaTrabalho(
          id: 1,
          nome: 'Gesso',
          ordem: 1,
          responsavelId: 3,
          responsavel: 'Pedro Santos',
          dataInicio: dia.add(const Duration(hours: 9)),
          dataConclusao: dia.add(const Duration(hours: 12)),
        ),
        EtapaTrabalho(
          id: 2,
          nome: 'Enceramento',
          ordem: 2,
          responsavelId: 2,
          dataInicio: inicioDaAtual,
        ),
      ],
    );
  }

  group('etapas', () {
    test('a anterior e a seguinte da etapa atual', () {
      final atual = trabalho();
      expect(etapaAnterior(atual)?.nome, 'Gesso');
      expect(etapaSeguinte(atual), isNull);
    });

    test('na primeira etapa não há etapa anterior', () {
      final primeira = Trabalho(
        id: 98,
        ordemTrabalhoId: 9,
        tipoTrabalho: 'Coroa',
        natureza: 'DIGITAL',
        cliente: 'Clínica de Teste',
        estadoOrdem: 'Por iniciar',
        etapas: const [
          EtapaTrabalho(id: 1, nome: 'Gesso', ordem: 1, responsavelId: 2),
          EtapaTrabalho(id: 2, nome: 'Enceramento', ordem: 2),
        ],
      );
      expect(etapaAnterior(primeira), isNull);
      expect(etapaSeguinte(primeira)?.nome, 'Enceramento');
    });
  });

  testWidgets('os meus: dados da etapa e nota da etapa anterior', (
    tester,
  ) async {
    await abrirOsMeus(tester);
    await tester.tap(find.text('Ver dados do trabalho'));
    await tester.pumpAndSettle();

    expect(find.text('Enceramento'), findsOneWidget);
    expect(find.textContaining('Iniciada em'), findsOneWidget);
    expect(find.text('Gesso · Pedro'), findsOneWidget);
    expect(find.text('Fresagem'), findsOneWidget);
    expect(find.text('A2'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    // A nota de transição do Gesso (ligada a essa etapa).
    expect(find.textContaining('margem do dente 15'), findsOneWidget);
    expect(find.text('Sem notas da etapa anterior.'), findsNothing);
    expect(find.text('NESTA ETAPA'), findsOneWidget);
  });

  testWidgets('os meus: a fotografia e a nota desta etapa ficam à vista', (
    tester,
  ) async {
    // Tirada nesta etapa, com a sua nota, e uma antiga ainda sem nota.
    final agora = DateTime.now();
    notasDemo.add((
      21,
      NotaTrabalho(
        id: 50,
        autor: 'Ana Martins',
        conteudo: notaDaFotografia(
          'Ponto de contacto ajustado.',
          'foto_501.jpg',
        ),
        dataCriacao: agora,
        etapaTrabalhoId: 102, // Enceramento
        etapa: 'Enceramento',
      ),
    ));
    fotografiasDemo[21] = [
      FicheiroTrabalho(
        id: 501,
        nome: 'foto_501.jpg',
        tipo: 'Fotografia',
        carregadoPor: 'Ana Martins',
        dataCarregamento: agora,
        comentarioId: 50,
      ),
      FicheiroTrabalho(
        id: 502,
        nome: 'foto_502.jpg',
        tipo: 'Fotografia',
        carregadoPor: 'Ana Martins',
        dataCarregamento: agora,
      ),
    ];
    bytesDemo[501] = png;
    bytesDemo[502] = png;

    await abrirOsMeus(tester);
    await tester.tap(find.text('Ver dados do trabalho'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Ponto de contacto ajustado.'), findsOneWidget);
    expect(find.textContaining('Anexo:'), findsNothing);
    expect(find.text('Fotografia sem nota'), findsOneWidget);
    final miniaturas = find.byWidgetPredicate(
      (widget) => widget is Image && widget.semanticLabel == 'Fotografia',
    );
    expect(miniaturas, findsNWidgets(2));

    // Tocar na fotografia mostra-a em grande.
    await tester.tap(miniaturas.first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fechar'), findsOneWidget);
    await tester.tap(find.byTooltip('Fechar'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fechar'), findsNothing);
  });

  testWidgets('os meus: sem notas da etapa anterior', (tester) async {
    notasDemo.clear();
    await abrirOsMeus(tester);
    await tester.tap(find.text('Ver dados do trabalho'));
    await tester.pumpAndSettle();
    expect(find.text('Sem notas da etapa anterior.'), findsOneWidget);
    expect(
      find.text('Ainda sem notas nem fotografias nesta etapa.'),
      findsOneWidget,
    );
  });

  testWidgets('os meus: nota, com ou sem fotografia, sem sair da lista', (
    tester,
  ) async {
    await abrirOsMeus(tester);
    await tester.tap(find.text('Ver dados do trabalho'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nota'));
    await tester.pumpAndSettle();
    expect(find.text('Adicionar Nota'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, 'Falta polir.');
    await tester.tap(find.text('Guardar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Nota adicionada'), findsOneWidget);
    expect(notasDemo.last.$1, 21);
    expect(notasDemo.last.$2.conteudo, 'Falta polir.');
    // Fica logo à vista em "Nesta etapa".
    expect(find.text('Falta polir.'), findsOneWidget);
    expect(
      find.text('Ainda sem notas nem fotografias nesta etapa.'),
      findsNothing,
    );

    // Um só botão: a fotografia junta-se na janela da nota.
    expect(find.text('Foto'), findsNothing);
    await tester.tap(find.text('Nota'));
    await tester.pumpAndSettle();
    expect(find.text('Câmara'), findsOneWidget);
    expect(find.text('Galeria'), findsOneWidget);
  });

  testWidgets('os meus: tocar no cartão abre o trabalho', (tester) async {
    await abrirOsMeus(tester);
    await tester.tap(find.text('Coroa'));
    await tester.pumpAndSettle();
    expect(find.text('ETAPA ATIVA'), findsOneWidget);
    expect(find.text('Concluir Etapa'), findsOneWidget);

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver dados do trabalho'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir trabalho ›'));
    await tester.pumpAndSettle();
    expect(find.text('ETAPA ATIVA'), findsOneWidget);
  });
}
