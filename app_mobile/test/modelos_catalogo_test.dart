import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_mobile/cliente/dados/encomenda_nova.dart';
import 'package:app_mobile/cliente/dados/servidor_cliente.dart';

void main() {
  const tipo = TipoTrabalho(id: 3, nome: 'Guia');
  const trabalhos = [
    TrabalhoNovo(tipo: tipo, dentes: [11, 12]),
    TrabalhoNovo(tipo: tipo, cor: 'A2', dentes: [21]),
  ];
  test('lê o catálogo publicado (o tipo não tem natureza)', () {
    final json = {'id': 3, 'nome': 'Guia', 'descricao': null, 'ativo': true};
    final lido = TipoTrabalho.deJson(json);
    expect(lido.id, 3);
    expect(lido.nome, 'Guia');
    expect(lido.descricao, isNull);
  });
  test('serializa dois trabalhos segundo o POST /ordens', () {
    final encomenda = EncomendaNova(
      natureza: 'DIGITAL',
      medico: 'Ana',
      paciente: 'A',
      idadePaciente: 0,
      sexoPaciente: 'M',
      observacoes: 'Teste',
      dataProximaConsulta: DateTime(2027, 1, 5),
      trabalhos: trabalhos,
    );
    expect(encomenda.paraJson(), {
      'natureza': 'DIGITAL',
      'nome_medico_responsavel': 'Ana',
      'nome_paciente': 'A',
      'idade_paciente': 0,
      'sexo_paciente': 'M',
      'observacoes': 'Teste',
      'data_proxima_consulta': '2027-01-05',
      'trabalhos': [
        {
          'tipo_trabalho_id': 3,
          'dentes': [11, 12],
        },
        {
          'tipo_trabalho_id': 3,
          'cor': 'A2',
          'dentes': [21],
        },
      ],
    });
  });
  test(
    'recupera o segundo anexo sem repetir a ordem nem o primeiro anexo',
    () async {
      final chamadas = <String>[];
      final envio = EnvioEncomenda(
        criar: (caminho, dados) async {
          chamadas.add(caminho);
          return {'id': 42};
        },
        anexar: (caminho, tipo, nome, bytes) async {
          expect(caminho, '/ordens/42/ficheiros');
          chamadas.add(tipo);
          if (chamadas.length == 3) throw Exception('Falha');
        },
      );
      final encomenda = EncomendaNova(
        natureza: 'FISICO',
        medico: 'Ana',
        dataProximaConsulta: DateTime(2027, 1, 5),
        trabalhos: trabalhos,
        ficheiros: [Anexo('a.stl', Uint8List(1))],
        fotografias: [Anexo('b.jpg', Uint8List(1))],
      );
      await expectLater(envio.enviar(encomenda), throwsException);
      expect(await envio.enviar(encomenda), 42);
      expect(chamadas, ['/ordens', 'STL', 'Fotografia', 'Fotografia']);
    },
  );
}
