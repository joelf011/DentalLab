import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/cliente/dados/encomenda_nova.dart';
import 'package:app_mobile/cliente/dados/servidor_cliente.dart';
import 'package:app_mobile/comum/api.dart';
import 'package:app_mobile/configuracao.dart';

void main() {
  test(
    'grava uma ordem com dois trabalhos e dois anexos no backend local',
    () async {
      expect(['localhost', '127.0.0.1'], contains(Uri.parse(urlApi).host));
      expect(usarDadosDemo, isFalse);
      final login = await pedidoPost('/tokens', {
        'email': 'clinica.teste@dentallab.local',
        'password': const String.fromEnvironment('TEST_PASSWORD'),
      });
      final utilizador = login['utilizador'];
      Sessao.atual = Sessao(
        id: utilizador['id'],
        nome: utilizador['nome'],
        email: utilizador['email'],
        cargo: utilizador['cargo'],
        perfil: Perfil.cliente,
        token: login['token'],
      );
      addTearDown(() => Sessao.atual = null);
      const cliente = ServidorCliente();
      final tipos = await cliente.obterTiposTrabalho();
      // A próxima consulta tem de ser de hoje em diante: daqui a uma semana.
      final agora = DateTime.now();
      final consulta = DateTime(agora.year, agora.month, agora.day + 7);
      final encomenda = EncomendaNova(
        natureza: 'DIGITAL',
        medico: 'Médico de teste',
        paciente: 'Teste local API Rodrigo',
        dataProximaConsulta: consulta,
        trabalhos: [
          TrabalhoNovo(tipo: tipos.first, dentes: [11, 12]),
          TrabalhoNovo(tipo: tipos.last, dentes: [21]),
        ],
        ficheiros: [
          Anexo(
            'teste.stl',
            Uint8List.fromList('solid teste\nendsolid teste'.codeUnits),
          ),
        ],
        fotografias: [
          Anexo(
            'teste.png',
            Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
          ),
        ],
      );
      final id = await cliente.enviarEncomenda(encomenda);
      final gravada = (await cliente.obterEncomendas()).singleWhere(
        (ordem) => ordem.id == id,
      );
      expect(gravada.natureza, 'DIGITAL');
      expect(gravada.dataProximaConsulta, consulta);
      expect(
        gravada.trabalhos.map((trabalho) => trabalho.dentes),
        containsAll([
          [11, 12],
          [21],
        ]),
      );
      final anexos = await pedidoGet('/ordens/$id/ficheiros') as List;
      expect(
        anexos.map((ficheiro) => ficheiro['nome']),
        unorderedEquals(['teste.stl', 'teste.png']),
      );
      expect(
        anexos.map((ficheiro) => ficheiro['tipo']),
        unorderedEquals(['STL', 'Fotografia']),
      );
    },
    skip: !const bool.fromEnvironment('TEST_API_LOCAL'),
  );
}
