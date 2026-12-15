import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/app.dart';
import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/cliente/alertas/widget_cartao_notificacao.dart';
import 'package:app_mobile/cliente/dados/dados_demo_cliente.dart';
import 'package:app_mobile/cliente/dados/notificacao.dart';
import 'package:app_mobile/colaborador/dados/dados_demo_colaborador.dart';

// Testes de Alertas, Notificações do colaborador, Conta e Perfil (com os
// dados de demonstração).
void main() {
  late List<Notificacao> notificacoesIniciais;
  late List<Notificacao> notificacoesColaboradorIniciais;

  // Os testes marcam notificações como lidas e fazem pedidos de alteração:
  // no fim repõem-se os dados originais.
  setUp(() {
    Sessao.atual = null;
    rotas.go(Rotas.login);
    notificacoesIniciais = List.of(notificacoesDemo);
    notificacoesColaboradorIniciais = List.of(notificacoesColaboradorDemo);
  });

  tearDown(() {
    notificacoesDemo
      ..clear()
      ..addAll(notificacoesIniciais);
    notificacoesColaboradorDemo
      ..clear()
      ..addAll(notificacoesColaboradorIniciais);
    pedidosAlteracaoDemo.clear();
  });

  Future<void> entrar(WidgetTester tester, String utilizador) async {
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await tester.enterText(find.byType(TextFormField).at(0), utilizador);
    await tester.enterText(find.byType(TextFormField).at(1), '123');
    await tester.tap(find.text('Entrar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  // O número dentro do sino.
  Finder numeroNoSino(String numero) {
    return find.descendant(of: find.byType(Badge), matching: find.text(numero));
  }

  testWidgets('alertas: sino, marcar todas como lidas', (tester) async {
    await entrar(tester, 'clinica');
    expect(numeroNoSino('2'), findsOneWidget);

    await tester.tap(find.text('Alertas'));
    await tester.pumpAndSettle();
    expect(find.text('2 não lidas'), findsOneWidget);
    expect(find.byType(CartaoNotificacao), findsNWidgets(4));

    await tester.tap(find.text('Marcar todas como lidas'));
    await tester.pumpAndSettle();
    expect(find.text('2 não lidas'), findsNothing);
    expect(numeroNoSino('2'), findsNothing);
  });

  testWidgets('alertas: tocar abre a encomenda e fica lida', (tester) async {
    await entrar(tester, 'clinica');
    await tester.tap(find.text('Alertas'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(CartaoNotificacao).first);
    await tester.pumpAndSettle();
    expect(find.text('Encomenda n.º 16'), findsOneWidget);

    await tester.tap(find.byTooltip('Voltar às encomendas'));
    await tester.pumpAndSettle();
    expect(find.text('1 não lida'), findsOneWidget);
    expect(numeroNoSino('1'), findsOneWidget);
  });

  testWidgets('notificações do colaborador: tocar abre o trabalho', (
    tester,
  ) async {
    await entrar(tester, 'colaborador');
    expect(numeroNoSino('1'), findsOneWidget);
    // Só o sino na barra de cima: para sair é no Perfil.
    expect(find.text('Sair'), findsNothing);

    await tester.tap(find.byTooltip('Notificações'));
    await tester.pumpAndSettle();
    expect(find.text('1 não lida'), findsOneWidget);
    expect(find.byType(CartaoNotificacao), findsNWidgets(2));
    expect(find.textContaining('Ordem n.º 12 · '), findsOneWidget);

    await tester.tap(find.byType(CartaoNotificacao).first);
    await tester.pumpAndSettle();
    expect(find.text('Ordem n.º 12'), findsOneWidget);
    expect(find.text('Coroa'), findsWidgets);

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();
    expect(find.text('1 não lida'), findsNothing);

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();
    expect(numeroNoSino('1'), findsNothing);
  });

  testWidgets('notificações do colaborador: marcar todas como lidas', (
    tester,
  ) async {
    await entrar(tester, 'colaborador');
    await tester.tap(find.byTooltip('Notificações'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Marcar todas como lidas'));
    await tester.pumpAndSettle();
    expect(find.text('1 não lida'), findsNothing);
    expect(find.text('Marcar todas como lidas'), findsNothing);

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();
    expect(numeroNoSino('1'), findsNothing);
  });

  testWidgets('notificações do colaborador: sem notificações, ao centro', (
    tester,
  ) async {
    notificacoesColaboradorDemo.clear();
    await entrar(tester, 'colaborador');
    expect(numeroNoSino('0'), findsNothing);

    await tester.tap(find.byTooltip('Notificações'));
    await tester.pumpAndSettle();
    final mensagem = find.text('Sem notificações');
    expect(mensagem, findsOneWidget);
    expect(tester.getCenter(mensagem).dx, 300);
  });

  testWidgets('conta: dados da clínica e terminar sessão', (tester) async {
    await entrar(tester, 'clinica');
    await tester.tap(find.text('Conta'));
    await tester.pumpAndSettle();
    expect(find.text('Dados da Clínica'), findsOneWidget);
    expect(find.text('501234567'), findsOneWidget);
    expect(find.text('+351 232 000 111'), findsOneWidget);

    await tester.tap(find.text('Terminar sessão'));
    await tester.pumpAndSettle();
    expect(find.text('Bem-vindo'), findsOneWidget);
    expect(Sessao.atual, isNull);
  });

  testWidgets('conta: alterar palavra-passe valida e confirma', (tester) async {
    await entrar(tester, 'clinica');
    await tester.tap(find.text('Conta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alterar palavra-passe'));
    await tester.pumpAndSettle();

    final campos = find.byType(TextFormField);
    await tester.enterText(campos.at(0), 'antiga123');
    await tester.enterText(campos.at(1), 'nova12345');
    await tester.enterText(campos.at(2), 'outra1234');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('As palavras-passe não coincidem.'), findsOneWidget);

    await tester.enterText(campos.at(2), 'nova12345');
    await tester.tap(find.text('Guardar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Palavra-passe alterada'), findsOneWidget);
  });

  testWidgets('conta: pedir alteração dos dados', (tester) async {
    await entrar(tester, 'clinica');
    await tester.tap(find.text('Conta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pedir alteração dos dados'));
    await tester.pumpAndSettle();

    // Os campos começam com os dados atuais: sem mudar nada, não envia.
    expect(find.text('Clínica Dental Horizonte'), findsWidgets);
    await tester.tap(find.text('Enviar pedido'));
    await tester.pumpAndSettle();
    expect(find.text('Altere pelo menos um dos dados.'), findsOneWidget);

    final campos = find.byType(TextFormField);
    await tester.enterText(campos.at(2), 'email-errado');
    await tester.tap(find.text('Enviar pedido'));
    await tester.pumpAndSettle();
    expect(find.text('Introduza um e-mail válido.'), findsOneWidget);

    await tester.enterText(campos.at(2), 'geral@horizonte.pt');
    await tester.enterText(campos.at(3), '+351 232 999 999');
    await tester.tap(find.text('Enviar pedido'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(
      find.text('Pedido enviado. O laboratório vai analisá-lo.'),
      findsOneWidget,
    );
    // Na Conta aparece o pedido à espera, e não se pode fazer outro.
    expect(find.textContaining('Aguarda a aprovação'), findsOneWidget);
    final linha = tester.widget<ListTile>(
      find.widgetWithText(ListTile, 'Pedir alteração dos dados'),
    );
    expect(linha.enabled, isFalse);
  });

  testWidgets('perfil do colaborador: dados e terminar sessão', (tester) async {
    await entrar(tester, 'colaborador');
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.text('ana@lcd.pt'), findsOneWidget);
    expect(find.text('AM'), findsOneWidget);

    await tester.tap(find.text('Terminar sessão'));
    await tester.pumpAndSettle();
    expect(find.text('Bem-vindo'), findsOneWidget);
  });
}
