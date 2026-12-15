import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/colaborador/dados/dados_demo_colaborador.dart';
import 'package:app_mobile/colaborador/dados/nota_trabalho.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/pagina_detalhe_trabalho.dart';
import 'package:app_mobile/comum/anexos.dart';
import 'package:app_mobile/comum/widgets/widget_texto_nota.dart';

// Testes das notas: os anexos ("Anexo: nome"), a nota de transição da etapa
// anterior e a lista das notas do trabalho (com os dados de demonstração).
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

  test('partirNota separa o texto dos anexos', () {
    final nota = partirNota(
      'Segue a receita.\nAnexo: receita.pdf\nAnexo: foto.JPG',
    );
    expect(nota.corpo, 'Segue a receita.');
    expect(nota.anexos, ['receita.pdf', 'foto.JPG']);
    expect(eFotografia('foto.JPG'), isTrue);
    expect(eFotografia('receita.pdf'), isFalse);
  });

  test('ficheiroComNome escolhe o mais recente com esse nome', () {
    const ficheiros = [
      FicheiroAnexo(id: 1, nome: 'foto.jpg'),
      FicheiroAnexo(id: 2, nome: 'foto.jpg'),
    ];
    expect(ficheiroComNome(ficheiros, 'foto.jpg')!.id, 2);
    expect(ficheiroComNome(ficheiros, 'outra.jpg'), isNull);
  });

  test('NotaTrabalho.deJson lê a etapa das notas de transição', () {
    final nota = NotaTrabalho.deJson({
      'id': 7,
      'autor': 'Ana Martins',
      'conteudo': 'Cuidado com a cor.',
      'data_criacao': '2026-12-15T10:00:00Z',
      'etapa_trabalho_id': 102,
      'etapa': 'Enceramento',
    });
    expect(nota.eDeTransicao, isTrue);
    expect(nota.etapa, 'Enceramento');
  });

  testWidgets('TextoNota: a fotografia é um link; o PDF abre-se no site', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TextoNota(
            texto: 'Veja os anexos.\nAnexo: foto.jpg\nAnexo: receita.pdf',
            ficheiros: [
              FicheiroAnexo(id: 1, nome: 'foto.jpg'),
              FicheiroAnexo(id: 2, nome: 'receita.pdf'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Veja os anexos.'), findsOneWidget);
    expect(find.text('foto.jpg'), findsOneWidget);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
    expect(find.text('receita.pdf · abre-se no site'), findsOneWidget);
    // O texto "Anexo:" não aparece tal como está
    expect(find.textContaining('Anexo:'), findsNothing);
  });

  testWidgets(
    'detalhe do trabalho: nota da etapa anterior e notas do trabalho',
    (tester) async {
      tester.view.physicalSize = const Size(600, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final trabalho = trabalhosDemo.firstWhere((t) => t.id == 21);
      await tester.pumpWidget(
        MaterialApp(home: PaginaDetalheTrabalho(trabalho: trabalho)),
      );
      await tester.pumpAndSettle();

      // A etapa ativa é o Enceramento: mostra a nota de transição do Gesso
      expect(
        find.textContaining('Nota da etapa anterior (Gesso)'),
        findsOneWidget,
      );
      // A lista das notas do trabalho, com a de transição marcada
      expect(find.text('NOTAS DO TRABALHO'), findsOneWidget);
      expect(find.textContaining('Transição · Gesso'), findsOneWidget);
      expect(
        find.text('A clínica pediu um tom ligeiramente mais claro.'),
        findsOneWidget,
      );
    },
  );
}
