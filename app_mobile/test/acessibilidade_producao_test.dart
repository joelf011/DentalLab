import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/colaborador/dados/dados_demo_colaborador.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/janela_concluir_etapa.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/janela_standby.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/pagina_detalhe_trabalho.dart';
import 'package:app_mobile/colaborador/inicio/pagina_inicio_colaborador.dart';
import 'package:app_mobile/colaborador/trabalhos/pagina_disponiveis.dart';
import 'package:app_mobile/colaborador/trabalhos/pagina_os_meus.dart';
import 'package:app_mobile/comum/tema/tema_app.dart';

// Acessibilidade dos ecrãs da produção (colaborador), com as regras do Flutter:
//   - androidTapTargetGuideline: as zonas de toque têm pelo menos 48 x 48;
//   - labeledTapTargetGuideline: cada botão tem uma descrição (texto, tooltip ou Semantics);
//   - textContrastGuideline: o texto lê-se bem sobre a cor de fundo.
// Usa os dados de demonstração e a sessão da Ana Martins.
void main() {
  setUp(() {
    Sessao.atual = const Sessao(
      id: 2,
      nome: 'Ana Martins',
      email: 'ana@lcd.pt',
      cargo: 'Colaborador',
      perfil: Perfil.colaborador,
    );
  });

  // Mostra um ecrã com o tema da app, num telemóvel alto, e espera que carregue.
  Future<void> mostrar(WidgetTester tester, Widget ecra) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(theme: TemaApp.claro, home: ecra));
    await tester.pumpAndSettle();
  }

  // As três regras de acessibilidade no ecrã que está aberto.
  Future<void> verificarRegras(WidgetTester tester) async {
    final semantica = tester.ensureSemantics();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantica.dispose();
  }

  testWidgets('Início do colaborador', (tester) async {
    await mostrar(
      tester,
      Scaffold(body: PaginaInicioColaborador(aoVerOsMeus: () {})),
    );
    await verificarRegras(tester);
  });

  testWidgets('Os Meus', (tester) async {
    await mostrar(tester, const Scaffold(body: PaginaOsMeus()));
    await verificarRegras(tester);
  });

  testWidgets('Disponíveis', (tester) async {
    await mostrar(tester, const Scaffold(body: PaginaDisponiveis()));
    await verificarRegras(tester);
  });

  testWidgets('Detalhe de um trabalho em execução', (tester) async {
    final trabalho = trabalhosDemo.firstWhere((t) => t.id == 21);
    await mostrar(tester, PaginaDetalheTrabalho(trabalho: trabalho));
    await verificarRegras(tester);
  });

  testWidgets('Detalhe de um trabalho disponível', (tester) async {
    final trabalho = trabalhosDemo.firstWhere((t) => t.id == 28);
    await mostrar(tester, PaginaDetalheTrabalho(trabalho: trabalho));
    await verificarRegras(tester);
  });

  testWidgets('Janela Concluir Etapa', (tester) async {
    final trabalho = trabalhosDemo.firstWhere((t) => t.id == 21);
    await mostrar(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => mostrarJanelaConcluirEtapa(context, trabalho),
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await verificarRegras(tester);
  });

  testWidgets('Janela Standby', (tester) async {
    final trabalho = trabalhosDemo.firstWhere((t) => t.id == 21);
    await mostrar(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => mostrarJanelaStandby(context, trabalho),
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await verificarRegras(tester);
  });
}
