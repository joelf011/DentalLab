import 'dart:typed_data';

import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/cliente/dados/notificacao.dart';
import 'package:app_mobile/colaborador/dados/colaborador.dart';
import 'package:app_mobile/colaborador/dados/dados_demo_colaborador.dart';
import 'package:app_mobile/colaborador/dados/ficheiro_trabalho.dart';
import 'package:app_mobile/colaborador/dados/nota_trabalho.dart';
import 'package:app_mobile/colaborador/dados/trabalho.dart';
import 'package:app_mobile/comum/anexos.dart';
import 'package:app_mobile/comum/api.dart';
import 'package:app_mobile/configuracao.dart';

// Pedidos de dados da vista do colaborador. O url da API vem no construtor
// e cada método é uma tarefa assíncrona (Future).
// Enquanto usarDadosDemo for true, devolvem os dados de demonstração;
// depois passam a usar http.get / http.post + jsonDecode.
class ServidorColaborador {
  const ServidorColaborador({this.url = urlApi});

  final String url;

  // Simula o tempo de resposta da API.
  Future<void> _esperar() =>
      Future<void>.delayed(const Duration(milliseconds: 300));

  // Trabalhos de todas as ordens em curso, com as suas etapas.
  Future<List<Trabalho>> obterTrabalhos({bool apenasAbertos = false}) async {
    if (usarDadosDemo) {
      await _esperar();
      return trabalhosDemo;
    }
    final caminho = apenasAbertos ? '/trabalhos?abertos=true' : '/trabalhos';
    final resposta = await pedidoGet(caminho) as List;
    return resposta
        .map(
          (linha) => Trabalho.deJson(Map<String, dynamic>.from(linha as Map)),
        )
        .toList();
  }

  // GET /api/trabalhos/:id: um trabalho com as suas etapas (para abrir o
  // trabalho de uma notificação).
  Future<Trabalho> obterTrabalho(int trabalhoId) async {
    if (usarDadosDemo) {
      await _esperar();
      return trabalhosDemo.firstWhere((trabalho) => trabalho.id == trabalhoId);
    }
    final dados = await pedidoGet('/trabalhos/$trabalhoId');
    return Trabalho.deJson(Map<String, dynamic>.from(dados as Map));
  }

  // GET /api/notificacoes: notificações de quem tem sessão,
  // das mais recentes para as mais antigas.
  Future<List<Notificacao>> obterNotificacoes() async {
    if (usarDadosDemo) {
      await _esperar();
      final lista = [...notificacoesColaboradorDemo];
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
      await _esperar();
      for (final notificacao in [...notificacoesColaboradorDemo]) {
        _marcarLidaDemo(notificacao.id);
      }
      return;
    }
    await pedidoPost('/notificacoes/lidas');
  }

  // Na demonstração, troca a notificação por uma cópia já lida.
  void _marcarLidaDemo(int notificacaoId) {
    for (var i = 0; i < notificacoesColaboradorDemo.length; i++) {
      final notificacao = notificacoesColaboradorDemo[i];
      if (notificacao.id == notificacaoId && !notificacao.lida) {
        notificacoesColaboradorDemo[i] = notificacao.marcadaComoLida();
      }
    }
  }

  // GET /api/colaboradores: colaboradores ativos, para atribuir a etapa
  // seguinte. Quem está ausente (férias, baixa...) não aparece.
  Future<List<Colaborador>> obterColaboradores() async {
    if (usarDadosDemo) {
      await _esperar();
      return colaboradoresDemo
          .where((colaborador) => colaborador.ativo && !colaborador.ausente)
          .toList();
    }
    final lista = await pedidoGet('/colaboradores') as List;
    return lista
        .map((linha) => Colaborador.deJson(linha))
        .where((colaborador) => !colaborador.ausente)
        .toList();
  }

  // Assumir a etapa atual: preenche responsavel_id e data_inicio.
  Future<void> assumirEtapa(int etapaTrabalhoId) async {
    if (usarDadosDemo) {
      await _esperar();
      return;
    }
    await pedidoPost('/etapas-trabalho/$etapaTrabalhoId/assumir');
  }

  // Concluir a etapa atual: preenche data_conclusao.
  // atribuicao: livre | eu | outro (com colaboradorId) — responsável da etapa seguinte
  // (com "eu" e "avancar", a etapa seguinte fica logo iniciada).
  // destino: avancar | prova (ordem passa a "Em prova").
  // nota: a nota de transição (opcional), ligada à etapa concluída, no mesmo pedido.
  Future<void> concluirEtapa(
    int etapaTrabalhoId, {
    required String atribuicao,
    int? colaboradorId,
    String nota = '',
    String destino = 'avancar',
  }) async {
    if (usarDadosDemo) {
      await _esperar();
      return;
    }
    final corpo = <String, dynamic>{
      'atribuicao': atribuicao,
      'destino': destino,
      if (atribuicao == 'outro' && colaboradorId != null)
        'colaborador_id': colaboradorId,
      if (nota.trim().isNotEmpty) 'nota': nota.trim(),
    };
    await pedidoPost('/etapas-trabalho/$etapaTrabalhoId/concluir', corpo);
  }

  // POST /ordens/:id/estado: a ordem fica "Em espera" (o motivo é obrigatório).
  Future<void> colocarEmEspera(int ordemTrabalhoId, String motivo) async {
    if (usarDadosDemo) {
      await _esperar();
      return;
    }
    await pedidoPost('/ordens/$ordemTrabalhoId/estado', {
      'estado': 'Em espera',
      'motivo': motivo,
    });
  }

  // GET /trabalhos/:id/notas: as notas internas do trabalho (as mais antigas
  // primeiro), incluindo as de transição.
  // (com os dados de demonstração vêm logo, sem a espera simulada)
  Future<List<NotaTrabalho>> obterNotas(int trabalhoId) async {
    if (usarDadosDemo) {
      return notasDemo
          .where((n) => n.$1 == trabalhoId)
          .map((n) => n.$2)
          .toList();
    }
    final lista = await pedidoGet('/trabalhos/$trabalhoId/notas') as List;
    return lista
        .map((n) => NotaTrabalho.deJson(Map<String, dynamic>.from(n as Map)))
        .toList();
  }

  // GET /trabalhos/:id/ficheiros: os ficheiros internos do trabalho (para abrir
  // as fotografias anexadas às notas).
  Future<List<FicheiroAnexo>> obterFicheiros(int trabalhoId) async {
    if (usarDadosDemo) return const [];
    final lista = await pedidoGet('/trabalhos/$trabalhoId/ficheiros') as List;
    return lista
        .map((f) => FicheiroAnexo.deJson(Map<String, dynamic>.from(f as Map)))
        .toList();
  }

  // POST /api/trabalhos/:id/notas: comentário interno associado ao trabalho
  // (a clínica não o vê).
  // ficheiros: os ids dos anexos já enviados (ex.: a fotografia da nota), que
  // ficam ligados à nota e se apagam com ela.
  // etapaTrabalhoId: a etapa a que a nota diz respeito (tem de ser deste trabalho).
  Future<void> adicionarNota(
    int trabalhoId,
    String conteudo, {
    List<int> ficheiros = const [],
    int? etapaTrabalhoId,
  }) async {
    if (usarDadosDemo) {
      await _esperar();
      final id = DateTime.now().millisecondsSinceEpoch;
      notasDemo.add((
        trabalhoId,
        NotaTrabalho(
          id: id,
          autor: Sessao.atual?.nome ?? '',
          conteudo: conteudo,
          dataCriacao: DateTime.now(),
          etapaTrabalhoId: etapaTrabalhoId,
          etapa: _nomeDaEtapaDemo(trabalhoId, etapaTrabalhoId),
        ),
      ));
      final fotografias = fotografiasDemo[trabalhoId] ?? [];
      for (var i = 0; i < fotografias.length; i++) {
        if (ficheiros.contains(fotografias[i].id)) {
          fotografias[i] = fotografias[i].anexadaA(id);
        }
      }
      return;
    }
    await pedidoPost('/trabalhos/$trabalhoId/notas', {
      'conteudo': conteudo,
      if (ficheiros.isNotEmpty) 'ficheiros': ficheiros,
      'etapa_trabalho_id': ?etapaTrabalhoId,
    });
  }

  // Na demonstração, o nome da etapa (como em vw_comentario).
  String? _nomeDaEtapaDemo(int trabalhoId, int? etapaTrabalhoId) {
    for (final trabalho in trabalhosDemo) {
      if (trabalho.id != trabalhoId) continue;
      for (final etapa in trabalho.etapas) {
        if (etapa.id == etapaTrabalhoId) return etapa.nome;
      }
    }
    return null;
  }

  // POST /api/trabalhos/:id/ficheiros?tipo=Fotografia: fotografia interna do
  // trabalho (a clínica não a vê). Vai em bytes, para funcionar também na web.
  // nome: o nome do ficheiro, com a extensão (.jpg, .jpeg, .png, .heic ou .webp).
  // Devolve o id do ficheiro, para o anexar à nota.
  Future<int> adicionarFotografia(
    int trabalhoId,
    String nome,
    Uint8List bytes,
  ) async {
    if (usarDadosDemo) {
      await _esperar();
      final id = DateTime.now().millisecondsSinceEpoch;
      (fotografiasDemo[trabalhoId] ??= []).add(
        FicheiroTrabalho(
          id: id,
          nome: nome,
          tipo: 'Fotografia',
          carregadoPor: Sessao.atual?.nome ?? '',
          dataCarregamento: DateTime.now(),
        ),
      );
      bytesDemo[id] = bytes;
      return id;
    }
    final resposta = await enviarFicheiro(
      '/trabalhos/$trabalhoId/ficheiros',
      'Fotografia',
      nome,
      bytes,
    );
    return (resposta as Map)['id'] as int;
  }

  // GET /api/trabalhos/:id/ficheiros, só as fotografias tiradas nas etapas,
  // com a data e quem as enviou, da mais antiga para a mais recente.
  Future<List<FicheiroTrabalho>> obterFotografias(int trabalhoId) async {
    if (usarDadosDemo) {
      await _esperar();
      return [...?fotografiasDemo[trabalhoId]];
    }
    final lista = await pedidoGet('/trabalhos/$trabalhoId/ficheiros') as List;
    return lista
        .map((linha) => FicheiroTrabalho.deJson(linha))
        .where((ficheiro) => ficheiro.eFotografia)
        .toList();
  }

  // GET /api/ficheiros/:id: o conteúdo de um ficheiro (ex.: uma fotografia,
  // para a mostrar).
  Future<Uint8List> descarregarFicheiro(int ficheiroId) async {
    if (usarDadosDemo) {
      await _esperar();
      return bytesDemo[ficheiroId]!;
    }
    return descarregarBytes('/ficheiros/$ficheiroId');
  }
}
