import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/autenticacao/pagina_registo.dart';
import 'package:app_mobile/comum/validacoes.dart';
import 'package:app_mobile/comum/widgets/widget_campo_texto.dart';

// Os campos de palavra-passe: o botão do olho, o tamanho e a confirmação no registo.
void main() {
  // true se o texto do campo está escondido (bolinhas)
  bool escondido(WidgetTester tester) {
    return tester.widget<EditableText>(find.byType(EditableText)).obscureText;
  }

  testWidgets('o olho mostra e volta a esconder a palavra-passe', (
    tester,
  ) async {
    final controlador = TextEditingController(text: 'segredo123');
    addTearDown(controlador.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CampoTexto(
            etiqueta: 'Palavra-passe',
            controlador: controlador,
            oculto: true,
          ),
        ),
      ),
    );

    expect(escondido(tester), isTrue);

    await tester.tap(find.byTooltip('Mostrar a palavra-passe'));
    await tester.pump();
    expect(escondido(tester), isFalse);

    await tester.tap(find.byTooltip('Esconder a palavra-passe'));
    await tester.pump();
    expect(escondido(tester), isTrue);
  });

  testWidgets('um campo que não é palavra-passe não tem o olho', (
    tester,
  ) async {
    final controlador = TextEditingController();
    addTearDown(controlador.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CampoTexto(etiqueta: 'E-mail', controlador: controlador),
        ),
      ),
    );

    expect(escondido(tester), isFalse);
    expect(find.byTooltip('Mostrar a palavra-passe'), findsNothing);
  });

  test('a palavra-passe tem entre 8 e 72 caracteres, como na API', () {
    expect(validarPalavraPasse('1234567'), isNotNull);
    expect(validarPalavraPasse('12345678'), isNull);
    expect(validarPalavraPasse('a' * 72), isNull);
    expect(validarPalavraPasse('a' * 73), isNotNull);
  });

  testWidgets('o registo não avança se a confirmação for diferente', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PaginaRegisto()));

    // Passo 1: dados da clínica (só o nome é obrigatório)
    await tester.enterText(find.byType(TextFormField).first, 'Clínica Nova');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    // Passo 2: e-mail, palavra-passe e confirmação
    final campos = find.byType(TextFormField);
    expect(campos, findsNWidgets(3));
    await tester.enterText(campos.at(0), 'nova@clinica.pt');
    await tester.enterText(campos.at(1), 'segredo123');
    await tester.enterText(campos.at(2), 'segredo124');
    await tester.tap(find.text('Registar'));
    await tester.pumpAndSettle();

    expect(find.text('As palavras-passe não coincidem.'), findsOneWidget);
    // Continua no passo 2 (não tentou registar)
    expect(find.text('Dados de acesso'), findsOneWidget);
  });
}
