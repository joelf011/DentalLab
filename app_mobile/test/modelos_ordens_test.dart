import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/cliente/dados/encomenda.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_etiqueta_estado.dart';

// Testes dos modelos das ordens (deJson com o JSON da API) e dos 8 estados:
// o nome e a cor que a clínica e o laboratório veem.

// Uma ordem como vem do GET /ordens/:id (esquema "Ordem" em /api/v1/docs).
Map<String, dynamic> ordemDaApi() => {
  'id': 12,
  'cliente_id': 3,
  'cliente': 'Clínica Sorriso',
  'criado_por': 'Clínica Sorriso',
  'aceite_por': 'Administrador',
  'estado_ordem_id': 6,
  'estado': 'Em prova',
  'nome_medico_responsavel': 'Dr. João Pereira',
  'nome_paciente': 'Maria Silva',
  'sexo_paciente': 'F',
  'idade_paciente': 54,
  'data_proxima_consulta': '2026-12-15',
  'observacoes': 'Cor mais clara no 11.',
  'prazo_entrega': '2026-12-12',
  'data_criacao': '2026-12-01T10:30:00.000Z',
  'data_aceitacao': '2026-12-01T14:00:00.000Z',
  'data_inicio': '2026-12-02T09:15:00.000Z',
  'data_conclusao': null,
  'data_entrega': null,
  'motivo_espera': null,
  'motivo_rejeicao': null,
  'referencia': 'LCD-2026-0012',
  'estado_cliente': 'Processamento',
  'dias_para_prazo': 3,
  'situacao_prazo': 'Próximo',
  'trabalhos': [
    {
      'id': 30,
      'tipo_trabalho': 'Coroa em zircónia',
      'cor': 'A2',
      'dentes': [11, 12],
    },
    {
      'id': 31,
      'tipo_trabalho': 'Goteira',
      'cor': null,
      'dentes': [21],
    },
  ],
  'natureza': 'FISICO',
};

// Um comentário como vem do GET /ordens/:id/comentarios (esquema "Comentario").
Map<String, dynamic> comentarioDaApi({required bool daClinica}) => {
  'id': 7,
  'ordem_trabalho_id': 12,
  'trabalho_id': null,
  'utilizador_id': daClinica ? 4 : 1,
  'autor': daClinica ? 'Clínica Sorriso' : 'Administrador',
  'cargo_autor': daClinica ? 'Cliente' : 'Administrador',
  'conteudo': 'A prova fica para sexta-feira.',
  'data_criacao': '2026-12-03T16:45:00.000Z',
  'data_edicao': null,
  'da_clinica': daClinica,
};

void main() {
  group('Encomenda.deJson', () {
    test('lê os dados da ordem', () {
      final encomenda = Encomenda.deJson(ordemDaApi());

      expect(encomenda.id, 12);
      expect(encomenda.clienteId, 3);
      expect(encomenda.estado, 'Em prova');
      expect(encomenda.medico, 'Dr. João Pereira');
      expect(encomenda.natureza, 'FISICO');
      expect(encomenda.paciente, 'Maria Silva');
      expect(encomenda.sexoPaciente, 'F');
      expect(encomenda.idadePaciente, 54);
      expect(encomenda.observacoes, 'Cor mais clara no 11.');
      expect(encomenda.motivoEspera, isNull);
      expect(encomenda.motivoRejeicao, isNull);
      expect(encomenda.comentarios, isEmpty);
    });

    test('lê as datas: com hora (em UTC) e só o dia (prazos)', () {
      final encomenda = Encomenda.deJson(ordemDaApi());

      // a data com hora passa para a hora local, mas é o mesmo momento
      expect(encomenda.dataCriacao.toUtc(), DateTime.utc(2026, 12, 1, 10, 30));
      expect(encomenda.dataCriacao.isUtc, isFalse);
      // os prazos vêm só com o dia, e o dia não muda
      expect(encomenda.prazoEntrega, DateTime(2026, 12, 12));
      expect(encomenda.dataProximaConsulta, DateTime(2026, 12, 15));
      expect(encomenda.dataConclusao, isNull);
      expect(encomenda.dataEntrega, isNull);
    });

    test('o histórico usa as datas que existem', () {
      final encomenda = Encomenda.deJson(ordemDaApi());

      expect(encomenda.historico.map((evento) => evento.descricao), [
        'Encomenda criada',
        'Aceite pelo laboratório',
        'Produção iniciada',
      ]);
    });

    test('os campos que podem faltar ficam a null', () {
      final json = ordemDaApi()
        ..['nome_paciente'] = null
        ..['sexo_paciente'] = null
        ..['idade_paciente'] = null
        ..['prazo_entrega'] = null
        ..['data_aceitacao'] = null
        ..['trabalhos'] = <dynamic>[];
      final encomenda = Encomenda.deJson(json);

      expect(encomenda.paciente, isNull);
      expect(encomenda.sexoPaciente, isNull);
      expect(encomenda.idadePaciente, isNull);
      expect(encomenda.prazoEntrega, isNull);
      expect(encomenda.dataAceitacao, isNull);
      expect(encomenda.trabalhos, isEmpty);
      expect(encomenda.resumoTrabalhos, 'Sem trabalhos');
    });

    test('recebe os comentários à parte', () {
      final encomenda = Encomenda.deJson(
        ordemDaApi(),
        comentarios: [Comentario.deJson(comentarioDaApi(daClinica: true))],
      );

      expect(encomenda.comentarios, hasLength(1));
      expect(encomenda.comentarios.first.id, 7);
    });
  });

  group('Encomenda.percentagem (o progresso que a clínica vê)', () {
    test('lê as etapas feitas e o total, e calcula a percentagem', () {
      final encomenda = Encomenda.deJson({
        ...ordemDaApi(),
        'etapas_concluidas': 3,
        'etapas_total': 4,
      });
      expect(encomenda.etapasConcluidas, 3);
      expect(encomenda.etapasTotal, 4);
      expect(encomenda.percentagem, 75);
    });

    test('sem etapas (ou API sem os números): 0%', () {
      expect(Encomenda.deJson(ordemDaApi()).percentagem, 0);
    });

    test('concluída, entregue ou rejeitada: 100%', () {
      for (final estado in ['Concluído', 'Entregue', 'Rejeitado']) {
        final encomenda = Encomenda.deJson({
          ...ordemDaApi(),
          'estado': estado,
          'etapas_concluidas': 1,
          'etapas_total': 4,
        });
        expect(encomenda.percentagem, 100, reason: estado);
      }
    });
  });

  group('TrabalhoEncomenda.deJson', () {
    test('lê os trabalhos da ordem', () {
      final encomenda = Encomenda.deJson(ordemDaApi());
      final coroa = encomenda.trabalhos[0];
      final goteira = encomenda.trabalhos[1];

      expect(encomenda.trabalhos, hasLength(2));
      expect(coroa.id, 30);
      expect(coroa.tipoTrabalho, 'Coroa em zircónia');
      expect(coroa.cor, 'A2');
      expect(coroa.dentes, [11, 12]);
      expect(goteira.cor, isNull);
      expect(goteira.dentes, [21]);
      expect(encomenda.resumoTrabalhos, 'Coroa em zircónia + 1');
    });
  });

  group('Comentario.deJson', () {
    test('mensagem da clínica', () {
      final comentario = Comentario.deJson(comentarioDaApi(daClinica: true));

      expect(comentario.id, 7);
      expect(comentario.autor, 'Clínica Sorriso');
      expect(comentario.conteudo, 'A prova fica para sexta-feira.');
      expect(comentario.daClinica, isTrue);
      expect(comentario.dataCriacao.toUtc(), DateTime.utc(2026, 12, 3, 16, 45));
    });

    test('mensagem do laboratório', () {
      final comentario = Comentario.deJson(comentarioDaApi(daClinica: false));

      expect(comentario.autor, 'Administrador');
      expect(comentario.daClinica, isFalse);
    });
  });

  group('Os 8 estados da BD', () {
    // Para cada estado: [nome para a clínica, cor da clínica, cor do laboratório].
    // O laboratório vê o estado tal como está na BD.
    const esperado = {
      'Em avaliação': [
        'Iniciar',
        CoresApp.douradoEscuro,
        CoresApp.douradoEscuro,
      ],
      'Rejeitado': ['Rejeitado', CoresApp.erro, CoresApp.erro],
      'Por iniciar': [
        'Iniciar',
        CoresApp.douradoEscuro,
        CoresApp.douradoEscuro,
      ],
      'Em processamento': ['Processamento', CoresApp.info, CoresApp.info],
      'Em espera': ['Processamento', CoresApp.info, CoresApp.aviso],
      'Em prova': ['Processamento', CoresApp.info, CoresApp.douradoEscuro],
      'Concluído': ['Concluído', CoresApp.sucesso, CoresApp.sucesso],
      'Entregue': ['Concluído', CoresApp.sucesso, CoresApp.sucesso],
    };

    test('a lista de estados é a da tabela estado_ordem', () {
      expect(estadosOrdem, esperado.keys.toList());
    });

    // Mostra a etiqueta e devolve a cor do texto.
    Future<Color?> corDaEtiqueta(
      WidgetTester tester,
      String estado, {
      required bool paraClinica,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EtiquetaEstado(estado: estado, paraClinica: paraClinica),
          ),
        ),
      );
      final texto = tester.widget<Text>(find.byType(Text));
      return texto.style?.color;
    }

    for (final entrada in esperado.entries) {
      final estado = entrada.key;
      final nomeClinica = entrada.value[0] as String;
      final corClinica = entrada.value[1] as Color;
      final corLaboratorio = entrada.value[2] as Color;

      testWidgets('"$estado": a clínica vê "$nomeClinica"', (tester) async {
        expect(textoDoEstado(estado, paraClinica: true), nomeClinica);
        final cor = await corDaEtiqueta(tester, estado, paraClinica: true);
        expect(find.text(nomeClinica), findsOneWidget);
        expect(cor, corClinica);
      });

      testWidgets('"$estado": o laboratório vê "$estado"', (tester) async {
        expect(textoDoEstado(estado), estado);
        final cor = await corDaEtiqueta(tester, estado, paraClinica: false);
        expect(find.text(estado), findsOneWidget);
        expect(cor, corLaboratorio);
      });
    }
  });
}
