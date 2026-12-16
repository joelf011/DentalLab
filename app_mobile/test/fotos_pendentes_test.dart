import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/colaborador/dados/fotos_pendentes.dart';

// Fila das fotografias do colaborador por enviar (fotos_pendentes).
void main() {
  FotoPendente foto(int id) => FotoPendente(
    id: id,
    trabalhoId: 7,
    caminhoLocal: '/documentos/foto_$id.jpg',
    nome: 'foto_$id.jpg',
    criadoEm: DateTime(2026, 12, 9, 15),
  );

  test('uma linha da tabela passa a FotoPendente', () {
    final lida = FotoPendente.deLinha({
      'id': 3,
      'trabalho_id': 7,
      'caminho_local': '/documentos/foto_1.jpg',
      'nome': 'foto_1.jpg',
      'criado_em': '2026-12-09T15:00:00.000',
    });
    expect(lida.id, 3);
    expect(lida.trabalhoId, 7);
    expect(lida.caminhoLocal, '/documentos/foto_1.jpg');
    expect(lida.nome, 'foto_1.jpg');
    expect(lida.criadoEm, DateTime(2026, 12, 9, 15));
    expect(lida.nota, isNull); // linhas da versão 1 da tabela
    expect(lida.notaEnviada, isFalse);
  });

  test('a fotografia leva a sua nota, e sabe se já foi enviada', () {
    final lida = FotoPendente.deLinha({
      'id': 4,
      'trabalho_id': 7,
      'caminho_local': '/documentos/foto_2.jpg',
      'nome': 'foto_2.jpg',
      'criado_em': '2026-12-09T15:30:00.000',
      'nota': 'Bolha junto ao 15.',
      'nota_enviada': 1,
    });
    expect(lida.nota, 'Bolha junto ao 15.');
    expect(lida.notaEnviada, isTrue);
  });

  test('a que a API aceita sai da fila; a que falha fica', () async {
    final tentadas = <int>[];
    final removidas = <int>[];

    final enviadas = await enviarFila(
      [foto(1), foto(2), foto(3)],
      enviar: (foto) async {
        tentadas.add(foto.id);
        if (foto.id == 2) {
          throw Exception('Não foi possível ligar ao servidor.');
        }
      },
      remover: (foto) async => removidas.add(foto.id),
    );

    expect(tentadas, [1, 2, 3]); // uma falha não pára as seguintes
    expect(removidas, [1, 3]);
    expect(enviadas, 2);
  });

  test('sem rede nenhuma, fica tudo na fila', () async {
    final removidas = <int>[];

    final enviadas = await enviarFila(
      [foto(1), foto(2)],
      enviar: (foto) async => throw Exception('sem rede'),
      remover: (foto) async => removidas.add(foto.id),
    );

    expect(removidas, isEmpty);
    expect(enviadas, 0);
  });

  test('com os dados de demonstração não há fila (envio direto)', () {
    expect(FotosPendentes.disponivel, isFalse);
  });
}
