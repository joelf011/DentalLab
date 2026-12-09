import 'dart:typed_data';

import 'package:app_mobile/colaborador/dados/colaborador.dart';
import 'package:app_mobile/colaborador/dados/dados_demo_colaborador.dart';
import 'package:app_mobile/colaborador/dados/trabalho.dart';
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
  Future<List<Trabalho>> obterTrabalhos() async {
    await _esperar();
    return trabalhosDemo;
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
    await _esperar();
  }

  // Concluir a etapa atual: preenche data_conclusao.
  // atribuicao: livre | eu | outro (com colaboradorId) — responsável da etapa seguinte.
  // destino: avancar | prova (ordem passa a "Em prova").
  Future<void> concluirEtapa(
    int etapaTrabalhoId, {
    required String atribuicao,
    int? colaboradorId,
    String nota = '',
    String destino = 'avancar',
  }) async {
    await _esperar();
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

  // POST /api/trabalhos/:id/notas: comentário interno associado ao trabalho
  // (a clínica não o vê).
  Future<void> adicionarNota(int trabalhoId, String conteudo) async {
    if (usarDadosDemo) {
      await _esperar();
      return;
    }
    await pedidoPost('/trabalhos/$trabalhoId/notas', {'conteudo': conteudo});
  }

  // POST /api/trabalhos/:id/ficheiros?tipo=Fotografia: fotografia interna do
  // trabalho (a clínica não a vê). Vai em bytes, para funcionar também na web.
  // nome: o nome do ficheiro, com a extensão (.jpg, .jpeg, .png, .heic ou .webp).
  Future<void> adicionarFotografia(
    int trabalhoId,
    String nome,
    Uint8List bytes,
  ) async {
    if (usarDadosDemo) {
      await _esperar();
      return;
    }
    await enviarFicheiro(
      '/trabalhos/$trabalhoId/ficheiros',
      'Fotografia',
      nome,
      bytes,
    );
  }
}
