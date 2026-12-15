import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/cliente/alertas/widget_cartao_notificacao.dart';
import 'package:app_mobile/cliente/dados/notificacao.dart';
import 'package:app_mobile/colaborador/dados/servidor_colaborador.dart';
import 'package:app_mobile/colaborador/dados/trabalho.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_estado_vazio.dart';

// Notificações do sino da barra de cima. O colaborador recebe as etapas que o
// administrador lhe atribuiu; o administrador recebe as ordens novas e as
// mensagens das clínicas. Ao tocar numa notificação, fica lida e abre-se o
// trabalho.
// Rota: Rotas.notificacoes (abre por cima, com seta para voltar).
class PaginaNotificacoes extends StatefulWidget {
  const PaginaNotificacoes({super.key});

  @override
  State<PaginaNotificacoes> createState() => _PaginaNotificacoesState();
}

class _PaginaNotificacoesState extends State<PaginaNotificacoes> {
  final _servidor = const ServidorColaborador();
  late Future<List<Notificacao>> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = _servidor.obterNotificacoes();
  }

  void _recarregar() {
    setState(() {
      _futuro = _servidor.obterNotificacoes();
    });
  }

  Future<void> _marcarTodasLidas() async {
    try {
      await _servidor.marcarTodasLidas();
    } on Exception catch (erro) {
      _mostrarErro(erro);
      return;
    }
    if (!mounted) return;
    _recarregar();
  }

  // O trabalho que a notificação abre: o da etapa atribuída ou, nas do
  // administrador (ordem nova, mensagem da clínica), o primeiro da ordem.
  Future<Trabalho?> _trabalhoDa(Notificacao notificacao) async {
    final trabalhoId = notificacao.trabalhoId;
    if (trabalhoId != null) return _servidor.obterTrabalho(trabalhoId);
    final ordemId = notificacao.ordemTrabalhoId;
    if (ordemId == null) return null;
    final trabalhos = await _servidor.obterTrabalhos();
    for (final trabalho in trabalhos) {
      if (trabalho.ordemTrabalhoId == ordemId) return trabalho;
    }
    return null;
  }

  Future<void> _abrirNotificacao(Notificacao notificacao) async {
    final Trabalho? trabalho;
    try {
      if (!notificacao.lida) {
        await _servidor.marcarNotificacaoLida(notificacao.id);
      }
      trabalho = await _trabalhoDa(notificacao);
    } on Exception catch (erro) {
      _mostrarErro(erro);
      return;
    }
    if (!mounted) return;
    _recarregar();
    if (trabalho != null) {
      context.push(Rotas.detalheTrabalho, extra: trabalho);
    }
  }

  // Mostra em baixo a mensagem do erro (ex.: sem ligação ao servidor).
  void _mostrarErro(Exception erro) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(erro.toString().replaceFirst('Exception: ', ''))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notificações')),
      body: SafeArea(
        child: FutureBuilder<List<Notificacao>>(
          future: _futuro,
          builder: (context, snapshot) {
            if (snapshot.hasData) {
              return _lista(snapshot.data!);
            } else if (snapshot.hasError) {
              return const Center(child: Text('Ocorreu um erro'));
            }
            return const Center(child: CircularProgressIndicator());
          },
        ),
      ),
    );
  }

  Widget _lista(List<Notificacao> notificacoes) {
    if (notificacoes.isEmpty) {
      return const Center(
        child: EstadoVazio(
          mensagem: 'Sem notificações',
          icone: Icons.notifications_off_outlined,
        ),
      );
    }
    final porLer = notificacoes.where((n) => !n.lida).length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (porLer > 0)
          Row(
            children: [
              Expanded(
                child: Text(
                  porLer == 1 ? '1 não lida' : '$porLer não lidas',
                  style: const TextStyle(
                    fontSize: 12,
                    color: CoresApp.douradoEscuro,
                  ),
                ),
              ),
              TextButton(
                onPressed: _marcarTodasLidas,
                child: const Text('Marcar todas como lidas'),
              ),
            ],
          ),
        for (final notificacao in notificacoes)
          CartaoNotificacao(
            notificacao: notificacao,
            aoAbrir: _abrirNotificacao,
            nomeDaOrdem: 'Ordem',
          ),
      ],
    );
  }
}
