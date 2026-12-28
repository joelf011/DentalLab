import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/colaborador/dados/trabalho.dart';

// Testes das regras do Trabalho que decidem em que separador do colaborador
// aparece cada trabalho (Os Meus e Disponíveis).
void main() {
  const ana = 2;

  // Um trabalho com duas etapas: a primeira concluída e a segunda (a atual)
  // atribuída a quem se indicar, iniciada ou não.
  Trabalho trabalho(
    String estadoOrdem, {
    int? responsavel = ana,
    bool iniciada = false,
  }) {
    return Trabalho(
      id: 1,
      ordemTrabalhoId: 1,
      tipoTrabalho: 'Coroa',
      natureza: 'FISICO',
      cliente: 'Clínica de Teste',
      estadoOrdem: estadoOrdem,
      etapas: [
        EtapaTrabalho(
          id: 1,
          nome: 'Modelos em gesso',
          ordem: 1,
          responsavelId: ana,
          dataInicio: DateTime(2026, 12, 9, 14),
          dataConclusao: DateTime(2026, 12, 9, 15),
        ),
        EtapaTrabalho(
          id: 2,
          nome: 'Controlo de qualidade',
          ordem: 2,
          responsavelId: responsavel,
          dataInicio: iniciada ? DateTime(2026, 12, 9, 16) : null,
        ),
      ],
    );
  }

  group('Trabalho.eDe (Os Meus)', () {
    test('etapa atribuída por iniciar: aparece (Iniciar Etapa)', () {
      expect(trabalho('Por iniciar').eDe(ana), isTrue);
      expect(trabalho('Em processamento').eDe(ana), isTrue);
    });

    test('etapa iniciada: aparece (Concluir Etapa e Standby)', () {
      final emCurso = trabalho('Em processamento', iniciada: true);
      expect(emCurso.eDe(ana), isTrue);
      expect(emCurso.estaEmExecucaoPor(ana), isTrue);
    });

    test('ordem em prova: aparece, porque a prova não pára a produção', () {
      expect(trabalho('Em prova').eDe(ana), isTrue);
      final emCurso = trabalho('Em prova', iniciada: true);
      expect(emCurso.eDe(ana), isTrue);
      expect(emCurso.estaEmExecucaoPor(ana), isTrue);
    });

    test('ordem em espera: não aparece', () {
      expect(trabalho('Em espera', iniciada: true).eDe(ana), isFalse);
      expect(trabalho('Em espera').eDe(ana), isFalse);
    });

    test('ordem fechada ou por avaliar: não aparece', () {
      for (final estado in [
        'Em avaliação',
        'Rejeitado',
        'Concluído',
        'Entregue',
      ]) {
        expect(trabalho(estado).eDe(ana), isFalse, reason: estado);
      }
    });

    test('etapa de outra pessoa ou de ninguém: não aparece', () {
      expect(trabalho('Em processamento', responsavel: 4).eDe(ana), isFalse);
      expect(trabalho('Em processamento', responsavel: null).eDe(ana), isFalse);
    });
  });

  group('Trabalho.estaDisponivel', () {
    test('ordem em produção e etapa sem responsável', () {
      expect(trabalho('Por iniciar', responsavel: null).estaDisponivel, isTrue);
      expect(trabalho('Em prova', responsavel: null).estaDisponivel, isTrue);
      expect(trabalho('Em espera', responsavel: null).estaDisponivel, isFalse);
      expect(trabalho('Em processamento').estaDisponivel, isFalse);
    });
  });

  group('Trabalho.podeStandby', () {
    test('na prova não há standby; nos outros estados de produção há', () {
      expect(trabalho('Em prova', iniciada: true).podeStandby, isFalse);
      expect(trabalho('Em processamento', iniciada: true).podeStandby, isTrue);
    });
  });
}
