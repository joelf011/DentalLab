import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/colaborador/dados/ficheiro_trabalho.dart';
import 'package:app_mobile/colaborador/dados/fotos_pendentes.dart';
import 'package:app_mobile/colaborador/dados/nota_trabalho.dart';
import 'package:app_mobile/colaborador/dados/registo_etapa.dart';

// O que fica registado em cada etapa: notas, fotografias com a sua nota e
// fotografias ainda no telemóvel por enviar.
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

  FicheiroTrabalho fotografia(int id, int horas, String nome) {
    return FicheiroTrabalho(
      id: id,
      nome: nome,
      tipo: 'Fotografia',
      carregadoPor: 'Ana Martins',
      dataCarregamento: dia.add(Duration(hours: horas)),
    );
  }

  test('a nota da fotografia diz a etapa e o nome da fotografia', () {
    expect(
      notaDaFotografia('Bolha junto ao 15.', 'Gesso', 'foto_1.jpg'),
      'Bolha junto ao 15.\n\nFotografia da etapa Gesso: foto_1.jpg',
    );
  });

  test('da nota de uma fotografia fica só a descrição', () {
    final conteudo = notaDaFotografia(
      'Bolha junto ao 15.\nJá corrigida.',
      'Gesso',
      'foto_1.jpg',
    );
    final registo = RegistoEtapa.daNota(
      nota(1, 10, conteudo),
      fotografias: {'foto_1.jpg': fotografia(6, 10, 'foto_1.jpg')},
    );
    expect(registo.texto, 'Bolha junto ao 15.\nJá corrigida.');
    expect(registo.nomeFotografia, 'foto_1.jpg');
    expect(registo.fotografia?.id, 6);
    expect(registo.temFotografia, isTrue);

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
        nota(2, 12, notaDaFotografia('Com nota', 'Gesso', 'foto_2.jpg')),
        nota(3, 10, 'Falta polir.'),
        nota(4, 15, 'Depois da etapa'),
      ],
      ficheiros: [
        fotografia(1, 11, 'foto_1.jpg'), // enviada antes da nota obrigatória
        fotografia(2, 12, 'foto_2.jpg'),
      ],
    );
    expect(registos.map((registo) => registo.texto), [
      'Falta polir.',
      null, // foto_1.jpg, sem nota
      'Com nota',
    ]);
    expect(registos[1].fotografia?.nome, 'foto_1.jpg');
    expect(registos[2].fotografia?.nome, 'foto_2.jpg');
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

  test('a nota de transição conta só na etapa que foi concluída', () {
    // Com "Atribuir a mim", a etapa seguinte começa no mesmo instante em que a
    // nota de transição da anterior é escrita (às 14h).
    final notas = [
      nota(1, 14, 'Margem do 15 revista.', etapa: 1),
      nota(2, 16, 'Falta polir.'),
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
    expect(anterior.map((registo) => registo.texto), ['Margem do 15 revista.']);
    expect(atual.map((registo) => registo.texto), ['Falta polir.']);
  });

  test('a fotografia por enviar aparece com a imagem do telemóvel', () {
    final fotos = [
      // nota e fotografia por enviar
      FotoPendente(
        id: 1,
        trabalhoId: 7,
        caminhoLocal: '/documentos/foto_1.jpg',
        nome: 'foto_1.jpg',
        criadoEm: dia.add(const Duration(hours: 10)),
        nota: notaDaFotografia('Bolha', 'Gesso', 'foto_1.jpg'),
      ),
      // a nota já foi: vem da API
      FotoPendente(
        id: 2,
        trabalhoId: 7,
        caminhoLocal: '/documentos/foto_2.jpg',
        nome: 'foto_2.jpg',
        criadoEm: dia.add(const Duration(hours: 11)),
        nota: notaDaFotografia('Contacto', 'Gesso', 'foto_2.jpg'),
        notaEnviada: true,
      ),
    ];
    final porEnviar = {'foto_1.jpg': bytes, 'foto_2.jpg': bytes};
    final locais = registosPorEnviar(fotos, porEnviar, autor: 'Ana Martins');
    expect(locais, hasLength(1));
    expect(locais.single.texto, 'Bolha');
    expect(locais.single.bytes, bytes);

    final registos = registosEntre(
      dia,
      null,
      etapaId: 2,
      notas: [nota(9, 11, notaDaFotografia('Contacto', 'Gesso', 'foto_2.jpg'))],
      ficheiros: const [],
      porEnviar: porEnviar,
      locais: locais,
    );
    expect(registos.map((registo) => registo.texto), ['Bolha', 'Contacto']);
    expect(registos.last.bytes, bytes); // a fotografia ainda no telemóvel
    expect(registos.last.fotografia, isNull);
  });
}
