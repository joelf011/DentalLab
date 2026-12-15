import 'dart:typed_data';
import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/cliente/dados/clinica.dart';
import 'package:app_mobile/cliente/dados/dados_demo_cliente.dart';
import 'package:app_mobile/cliente/dados/encomenda.dart';
import 'package:app_mobile/cliente/dados/encomenda_nova.dart';
import 'package:app_mobile/cliente/dados/notificacao.dart';
import 'package:app_mobile/cliente/dados/pedido_alteracao.dart';
import 'package:app_mobile/comum/anexos.dart';
import 'package:app_mobile/comum/api.dart';
import 'package:app_mobile/configuracao.dart';

// Pedidos de dados da vista da clínica. O url da API vem no construtor e
// cada método é uma tarefa assíncrona (Future).
// Enquanto usarDadosDemo for true, devolvem os dados de demonstração;
// depois passam a usar http.get / http.post + jsonDecode.
// A clínica só recebe as suas encomendas: a API sabe quem é pelo token.
class ServidorCliente {
  const ServidorCliente({this.url = urlApi});

  final String url;

  // Simula o tempo de resposta da API.
  Future<void> _esperar() =>
      Future<void>.delayed(const Duration(milliseconds: 300));

  int get _clienteId => Sessao.atual!.clinica!.id;

  // GET /api/clientes/:id (vista vw_cliente): dados da clínica de quem tem sessão.
  Future<Clinica> obterClinica() async {
    if (usarDadosDemo) {
      await _esperar();
      return clinicasDemo.firstWhere((clinica) => clinica.id == _clienteId);
    }
    final dados = await pedidoGet('/clientes/$_clienteId');
    return Clinica.deJson(dados);
  }

  // GET /ordens: as encomendas da clínica, com os trabalhos de cada uma
  // (as mais recentes primeiro). Os comentários não vêm na lista: ver obterEncomenda.
  Future<List<Encomenda>> obterEncomendas() async {
    if (usarDadosDemo) {
      await _esperar();
      return encomendasDemo
          .where((encomenda) => encomenda.clienteId == _clienteId)
          .toList();
    }
    final lista = await pedidoGet('/ordens') as List;
    return lista.map((linha) => Encomenda.deJson(linha)).toList();
  }

  // GET /ordens/:id e GET /ordens/:id/comentarios: uma encomenda da clínica,
  // já com os comentários (null se não existir).
  Future<Encomenda?> obterEncomenda(int ordemTrabalhoId) async {
    if (usarDadosDemo) {
      final encomendas = await obterEncomendas();
      for (final encomenda in encomendas) {
        if (encomenda.id == ordemTrabalhoId) return encomenda;
      }
      return null;
    }
    final dados = await pedidoGet('/ordens/$ordemTrabalhoId');
    final lista =
        await pedidoGet('/ordens/$ordemTrabalhoId/comentarios') as List;
    return Encomenda.deJson(
      dados,
      comentarios: lista.map((linha) => Comentario.deJson(linha)).toList(),
    );
  }

  // GET /api/notificacoes: notificações de quem tem sessão,
  // das mais recentes para as mais antigas.
  Future<List<Notificacao>> obterNotificacoes() async {
    if (usarDadosDemo) {
      await _esperar();
      final idsDaClinica = encomendasDemo
          .where((encomenda) => encomenda.clienteId == _clienteId)
          .map((encomenda) => encomenda.id)
          .toSet();
      final lista = notificacoesDemo
          .where((n) => idsDaClinica.contains(n.ordemTrabalhoId))
          .toList();
      lista.sort((a, b) => b.dataCriacao.compareTo(a.dataCriacao));
      return lista;
    }
    final lista = await pedidoGet('/notificacoes') as List;
    return lista.map((linha) => Notificacao.deJson(linha)).toList();
  }

  // Quantas notificações estão por ler (número no sino).
  // GET /api/notificacoes?por_ler=true: só as que ainda não foram lidas.
  Future<int> contarNotificacoesPorLer() async {
    if (usarDadosDemo) {
      final notificacoes = await obterNotificacoes();
      return notificacoes.where((notificacao) => !notificacao.lida).length;
    }
    final lista = await pedidoGet('/notificacoes?por_ler=true') as List;
    return lista.length;
  }

  // POST /api/notificacoes/:id/lida: preenche data_leitura.
  Future<void> marcarNotificacaoLida(int notificacaoId) async {
    if (usarDadosDemo) {
      await _esperar();
      _marcarLidaDemo(notificacaoId);
      return;
    }
    await pedidoPost('/notificacoes/$notificacaoId/lida');
  }

  // POST /api/notificacoes/lidas: preenche data_leitura de todas as
  // notificações por ler.
  Future<void> marcarTodasLidas() async {
    if (usarDadosDemo) {
      final notificacoes = await obterNotificacoes();
      for (final notificacao in notificacoes) {
        _marcarLidaDemo(notificacao.id);
      }
      return;
    }
    await pedidoPost('/notificacoes/lidas');
  }

  // Na demonstração, troca a notificação por uma cópia já lida.
  void _marcarLidaDemo(int notificacaoId) {
    for (var i = 0; i < notificacoesDemo.length; i++) {
      final notificacao = notificacoesDemo[i];
      if (notificacao.id == notificacaoId && !notificacao.lida) {
        notificacoesDemo[i] = Notificacao(
          id: notificacao.id,
          mensagem: notificacao.mensagem,
          dataCriacao: notificacao.dataCriacao,
          ordemTrabalhoId: notificacao.ordemTrabalhoId,
          dataLeitura: DateTime.now(),
        );
      }
    }
  }

  // GET /api/tipos-trabalho (só os ativos)
  Future<List<TipoTrabalho>> obterTiposTrabalho() async {
    if (usarDadosDemo) return tiposTrabalhoDemo;
    final lista = await pedidoGet('/tipos-trabalho') as List;
    return [
      for (final tipo in lista)
        if (tipo['ativo'] != false) TipoTrabalho.deJson(tipo),
    ];
  }

  // POST /ordens cria a ordem e os trabalhos. Os anexos seguem pelo ID devolvido.
  // Devolve o número da nova ordem. A ordem começa "Em avaliação".
  Future<int> enviarEncomenda(
    EncomendaNova nova, {
    EnvioEncomenda? envio,
  }) async {
    if (!usarDadosDemo) return (envio ?? EnvioEncomenda()).enviar(nova);
    await _esperar();
    final id = encomendasDemo.last.id + 1;
    // Na demonstração, a encomenda passa a aparecer nos Pedidos.
    encomendasDemo.add(
      Encomenda(
        id: id,
        clienteId: _clienteId,
        estado: 'Em avaliação',
        medico: nova.medico,
        natureza: nova.natureza,
        paciente: nova.paciente,
        sexoPaciente: nova.sexoPaciente,
        idadePaciente: nova.idadePaciente,
        dataProximaConsulta: nova.dataProximaConsulta,
        observacoes: nova.observacoes,
        dataCriacao: DateTime.now(),
        trabalhos: [
          for (final trabalho in nova.trabalhos)
            TrabalhoEncomenda(
              id: 0,
              tipoTrabalho: trabalho.tipo.nome,
              cor: trabalho.cor,
              dentes: trabalho.dentes,
            ),
        ],
      ),
    );
    return id;
  }

  // GET /ordens/:id/ficheiros: os ficheiros da encomenda (os enviados com ela
  // e os anexos das notas, da clínica e do laboratório).
  Future<List<FicheiroAnexo>> obterFicheiros(int ordemTrabalhoId) async {
    if (usarDadosDemo) return const [];
    final lista = await pedidoGet('/ordens/$ordemTrabalhoId/ficheiros') as List;
    return lista
        .map((f) => FicheiroAnexo.deJson(Map<String, dynamic>.from(f as Map)))
        .toList();
  }

  // POST /api/ordens/:id/comentarios: comentário da clínica sobre a
  // encomenda (visível para o laboratório, que recebe uma notificação).
  Future<void> enviarComentario(int ordemTrabalhoId, String conteudo) async {
    if (usarDadosDemo) {
      await _esperar();
      return;
    }
    await pedidoPost('/ordens/$ordemTrabalhoId/comentarios', {
      'conteudo': conteudo,
    });
  }

  // GET /api/alteracoes-cliente: o último pedido de alteração dos dados da
  // clínica (null se nunca pediu nenhum). A API manda os mais recentes primeiro.
  Future<PedidoAlteracao?> obterUltimoPedidoAlteracao() async {
    if (usarDadosDemo) {
      await _esperar();
      final pedidos = pedidosAlteracaoDemo
          .where((pedido) => pedido.clienteId == _clienteId)
          .toList();
      return pedidos.isEmpty ? null : pedidos.last;
    }
    final lista = await pedidoGet('/alteracoes-cliente') as List;
    if (lista.isEmpty) return null;
    return PedidoAlteracao.deJson(lista.first);
  }

  // POST /api/alteracoes-cliente: pede ao laboratório para alterar os dados
  // da clínica. Só vão os campos que mudam (os outros ficam null).
  // O NIF não se pode alterar. Só pode haver um pedido à espera de cada vez:
  // se já houver, a API responde com erro e a mensagem é mostrada.
  Future<void> pedirAlteracaoDados({
    String? nome,
    String? moradaFaturacao,
    String? email,
    String? telefone,
  }) async {
    if (usarDadosDemo) {
      await _esperar();
      pedidosAlteracaoDemo.add(
        PedidoAlteracao(
          id: pedidosAlteracaoDemo.length + 1,
          clienteId: _clienteId,
          estado: 'pendente',
          dataPedido: DateTime.now(),
        ),
      );
      return;
    }
    final dados = <String, String>{};
    if (nome != null) dados['nome'] = nome;
    if (moradaFaturacao != null) dados['morada_faturacao'] = moradaFaturacao;
    if (email != null) dados['email'] = email;
    if (telefone != null) dados['telefone'] = telefone;
    await pedidoPost('/alteracoes-cliente', dados);
  }
}

// Mantém o ID e o índice dos anexos enviados durante a recuperação de uma falha.
class EnvioEncomenda {
  EnvioEncomenda({this.criar = pedidoPost, this.anexar = enviarFicheiro});
  final Future<dynamic> Function(String, Object) criar;
  final Future<dynamic> Function(String, String, String, Uint8List) anexar;
  int? id;
  int _seguinte = 0;
  bool _ocupado = false;
  Future<int> enviar(EncomendaNova nova) async {
    if (_ocupado) throw StateError('A encomenda já está a ser enviada.');
    _ocupado = true;
    try {
      id ??= (await criar('/ordens', nova.paraJson()))['id'] as int;
      final anexos = [...nova.ficheiros, ...nova.fotografias];
      while (_seguinte < anexos.length) {
        final ficheiro = anexos[_seguinte];
        await anexar(
          '/ordens/$id/ficheiros',
          ficheiro.tipo,
          ficheiro.nome,
          ficheiro.bytes,
        );
        _seguinte++;
      }
      return id!;
    } finally {
      _ocupado = false;
    }
  }
}
