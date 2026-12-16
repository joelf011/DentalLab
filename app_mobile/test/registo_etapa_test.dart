import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/colaborador/dados/ficheiro_trabalho.dart';
import 'package:app_mobile/colaborador/dados/fotos_pendentes.dart';
import 'package:app_mobile/colaborador/dados/nota_trabalho.dart';
import 'package:app_mobile/colaborador/dados/registo_etapa.dart';

// O que fica registado em cada etapa: notas, fotografias anexadas às notas,
// fotografias soltas e fotografias ainda no telemóvel por enviar.
void main() {
  final dia = DateTime(2026, 12, 10);
  final bytes = Uint8List.fromList([1, 2, 3]);

  NotaTrabalho nota(int id, int horas, String conteudo, {int? etapa}) {
    return NotaTrabalho(
      id: id,
      autor: 'Ana Martins',
      conteudo: conteudo,
      dataCriacao: dia.add(Duration(hours: horas)),
      etapaTrabalhoId: etapa,
    );
  }

  FicheiroTrabalho fotografia(
    int id,
    int horas,
    String nome, {
    int? comentarioId,
  }) {
    return FicheiroTrabalho(
      id: id,
      nome: nome,
      tipo: 'Fotografia',
      carregadoPor: 'Ana Martins',
      dataCarregamento: dia.add(Duration(hours: horas)),
      comentarioId: comentarioId,
    );
  }

  FotoPendente pendente(int id, int horas, String nome, {String? nota}) {
    return FotoPendente(
      id: id,
      trabalhoId: 7,
      caminhoLocal: '/documentos/$nome',
      nome: nome,
      criadoEm: dia.add(Duration(hours: horas)),
      nota: nota,
      etapaTrabalhoId: 2,
    );
  }

  test('a nota da fotografia leva o anexo na última linha, como no site', () {
    expect(
      notaDaFotografia('Bolha junto ao 15.', 'foto_1.jpg'),
      'Bolha junto ao 15.\nAnexo: foto_1.jpg',
    );
  });

  test('da nota fica o texto, as fotografias e os outros anexos', () {
    final registo = RegistoEtapa.daNota(
      nota(
        1,
        10,
        'Bolha junto ao 15.\nJá corrigida.\n'
        'Anexo: foto_1.jpg\nAnexo: modelo.stl',
        etapa: 2,
      ),
      ficheiros: {'foto_1.jpg': fotografia(6, 10, 'foto_1.jpg')},
    );
    expect(registo.texto, 'Bolha junto ao 15.\nJá corrigida.');
    expect(registo.etapaTrabalhoId, 2);
    expect(registo.fotografias.single.nome, 'foto_1.jpg');
    expect(registo.fotografias.single.ficheiro?.id, 6);
    expect(registo.outrosAnexos, ['modelo.stl']);

    final simples = RegistoEtapa.daNota(nota(2, 11, 'Falta polir.'));
    expect(simples.texto, 'Falta polir.');
    expect(simples.temFotografia, isFalse);
  });

  test('só os registos da etapa, do mais antigo para o mais recente', () {
    final registos = registosEntre(
      dia.add(const Duration(hours: 9)),
      dia.add(const Duration(hours: 14)),
      etapaId: 2,
      notas: [
        nota(1, 8, 'Antes da etapa'),
        nota(2, 12, notaDaFotografia('Com nota', 'foto_2.jpg'), etapa: 2),
        nota(3, 10, 'Falta polir.'),
        nota(4, 15, 'Depois da etapa'),
      ],
      ficheiros: [
        fotografia(1, 11, 'foto_1.jpg'), // enviada antes da nota obrigatória
        fotografia(2, 12, 'foto_2.jpg', comentarioId: 2),
      ],
    );
    expect(registos.map((registo) => registo.texto), [
      'Falta polir.',
      null, // foto_1.jpg, sem nota
      'Com nota',
    ]);
    expect(registos[1].fotografias.single.ficheiro?.nome, 'foto_1.jpg');
    expect(registos[2].fotografias.single.ficheiro?.nome, 'foto_2.jpg');
  });

  test('sem fim, conta tudo o que veio depois do início', () {
    final registos = registosEntre(
      dia.add(const Duration(hours: 9)),
      null,
      etapaId: 2,
      notas: [nota(1, 8, 'Antes'), nota(2, 20, 'Depois')],
      ficheiros: const [],
    );
    expect(registos.map((registo) => registo.texto), ['Depois']);
  });

  test('as notas ligadas a uma etapa contam só nessa etapa', () {
    // Com "Atribuir a mim", a etapa seguinte começa no mesmo instante em que a
    // nota de transição da anterior é escrita (às 14h).
    final notas = [
      nota(1, 14, 'Margem do 15 revista.', etapa: 1),
      nota(2, 16, 'Falta polir.'),
      // Enviada da fila depois de a etapa 1 acabar, mas tirada na etapa 1.
      nota(3, 17, notaDaFotografia('Modelo', 'foto_3.jpg'), etapa: 1),
    ];
    final anterior = registosEntre(
      dia.add(const Duration(hours: 9)),
      dia.add(const Duration(hours: 14)),
      etapaId: 1,
      notas: notas,
      ficheiros: const [],
    );
    final atual = registosEntre(
      dia.add(const Duration(hours: 14)),
      null,
      etapaId: 2,
      notas: notas,
      ficheiros: const [],
    );
    expect(anterior.map((registo) => registo.texto), [
      'Margem do 15 revista.',
      'Modelo',
    ]);
    expect(atual.map((registo) => registo.texto), ['Falta polir.']);
  });

  test('a fotografia por enviar aparece com a imagem do telemóvel', () {
    final fotos = [
      pendente(
        1,
        10,
        'foto_1.jpg',
        nota: notaDaFotografia('Bolha', 'foto_1.jpg'),
      ),
      pendente(2, 11, 'foto_2.jpg'), // guardada antes da nota obrigatória
    ];
    final locais = registosPorEnviar(fotos, {
      'foto_1.jpg': bytes,
      'foto_2.jpg': bytes,
    }, autor: 'Ana Martins');
    expect(locais.map((registo) => registo.texto), ['Bolha', null]);
    expect(locais.first.porEnviar, isTrue);
    expect(locais.first.etapaTrabalhoId, 2);
    expect(locais.first.fotografias.single.bytes, bytes);
    expect(locais.last.fotografias.single.nome, 'foto_2.jpg');
  });

  test('a fotografia já enviada, à espera da nota, não aparece repetida', () {
    // A fotografia chegou à API (solta), mas a nota ainda está na fila.
    final locais = registosPorEnviar(
      [
        pendente(
          1,
          10,
          'foto_1.jpg',
          nota: notaDaFotografia('Bolha', 'foto_1.jpg'),
        ),
      ],
      {'foto_1.jpg': bytes},
      autor: 'Ana Martins',
    );
    final registos = registosEntre(
      dia,
      null,
      etapaId: 2,
      notas: const [],
      ficheiros: [fotografia(5, 10, 'foto_1.jpg')],
      bytes: {'foto_1.jpg': bytes},
      locais: locais,
    );
    expect(registos, hasLength(1));
    expect(registos.single.texto, 'Bolha');
    expect(registos.single.porEnviar, isTrue);
  });
}
