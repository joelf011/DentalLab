import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:app_mobile/colaborador/dados/dados_demo_colaborador.dart';
import 'package:app_mobile/colaborador/dados/ficheiro_trabalho.dart';
import 'package:app_mobile/colaborador/dados/fotos_pendentes.dart';
import 'package:app_mobile/colaborador/dados/servidor_colaborador.dart';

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
    expect(lida.ficheiroId, isNull);
  });

  test('a fotografia leva a sua nota, a etapa e o id, se já foi enviada', () {
    final lida = FotoPendente.deLinha({
      'id': 4,
      'trabalho_id': 7,
      'caminho_local': '/documentos/foto_2.jpg',
      'nome': 'foto_2.jpg',
      'criado_em': '2026-12-09T15:30:00.000',
      'nota': 'Bolha junto ao 15.\nAnexo: foto_2.jpg',
      'etapa_trabalho_id': 45,
      'ficheiro_id': 123,
    });
    expect(lida.nota, 'Bolha junto ao 15.\nAnexo: foto_2.jpg');
    expect(lida.etapaTrabalhoId, 45);
    expect(lida.ficheiroId, 123);
  });

  group('enviarFotoPendente (com os dados de demonstração)', () {
    const servidor = ServidorColaborador();
    final bytes = Uint8List.fromList([1, 2, 3]);
    late List<(int, int)> guardados; // (linha, ficheiroId)

    setUp(() => guardados = []);
    tearDown(() {
      notasDemo.removeWhere((nota) => nota.$1 == 7);
      fotografiasDemo.remove(7);
      bytesDemo.clear();
    });

    Future<void> enviar(FotoPendente foto) {
      return enviarFotoPendente(
        foto,
        servidor: servidor,
        ler: (foto) async => bytes,
        guardarFicheiroId: (foto, id) async => guardados.add((foto.id, id)),
      );
    }

    FotoPendente pendente({int? ficheiroId}) {
      return FotoPendente(
        id: 1,
        trabalhoId: 7,
        caminhoLocal: '/documentos/foto_1.jpg',
        nome: 'foto_1.jpg',
        criadoEm: DateTime(2026, 12, 9, 15),
        nota: 'Bolha junto ao 15.\nAnexo: foto_1.jpg',
        etapaTrabalhoId: 45,
        ficheiroId: ficheiroId,
      );
    }

    test('primeiro a fotografia, depois a nota com o id e a etapa', () async {
      await enviar(pendente());

      final fotografia = fotografiasDemo[7]!.single;
      expect(guardados, [(1, fotografia.id)]); // o id fica logo guardado
      final nota = notasDemo.lastWhere((nota) => nota.$1 == 7).$2;
      expect(nota.conteudo, 'Bolha junto ao 15.\nAnexo: foto_1.jpg');
      expect(nota.etapaTrabalhoId, 45);
      expect(fotografia.comentarioId, nota.id); // anexada à nota
    });

    test('se a nota falhou antes, só envia a nota', () async {
      fotografiasDemo[7] = [
        FicheiroTrabalho(
          id: 123,
          nome: 'foto_1.jpg',
          tipo: 'Fotografia',
          carregadoPor: 'Ana Martins',
          dataCarregamento: DateTime(2026, 12, 9, 15),
        ),
      ];
      await enviar(pendente(ficheiroId: 123));

      expect(fotografiasDemo[7], hasLength(1)); // não voltou a enviar
      expect(guardados, isEmpty);
      expect(notasDemo.where((nota) => nota.$1 == 7), hasLength(1));
      expect(fotografiasDemo[7]!.single.comentarioId, isNotNull);
    });

    test('se a nota chegou e só a resposta se perdeu, não a repete', () async {
      fotografiasDemo[7] = [
        FicheiroTrabalho(
          id: 123,
          nome: 'foto_1.jpg',
          tipo: 'Fotografia',
          carregadoPor: 'Ana Martins',
          dataCarregamento: DateTime(2026, 12, 9, 15),
          comentarioId: 9,
        ),
      ];
      await enviar(pendente(ficheiroId: 123));

      expect(notasDemo.where((nota) => nota.$1 == 7), isEmpty);
    });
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
