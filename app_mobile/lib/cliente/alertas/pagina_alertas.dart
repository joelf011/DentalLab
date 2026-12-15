import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/cliente/alertas/widget_cartao_notificacao.dart';
import 'package:app_mobile/cliente/dados/encomenda.dart';
import 'package:app_mobile/cliente/dados/notificacao.dart';
import 'package:app_mobile/cliente/dados/servidor_cliente.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_estado_vazio.dart';
import 'package:app_mobile/comum/widgets/widget_pagina_atualizavel.dart';

// Separador "Alertas" da clínica: notificações lidas e por ler.
// Ao tocar numa notificação, fica lida e abre-se a encomenda.
// aoMudar: avisa o EcraCliente para atualizar o número do sino.
class PaginaAlertas extends StatefulWidget {
  const PaginaAlertas({super.key, required this.aoMudar});

  final VoidCallback aoMudar;

  @override
  State<PaginaAlertas> createState() => _PaginaAlertasState();
}

class _PaginaAlertasState extends State<PaginaAlertas> {
  final _servidor = const ServidorCliente();
  late Future<List<Notificacao>> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = _servidor.obterNotificacoes();
  }

  // Volta a pedir as notificações e atualiza o sino.
  Future<void> _recarregar() async {
    final dados = await _servidor.obterNotificacoes();
    if (!mounted) return;
    setState(() {
      _futuro = Future.value(dados);
    });
    widget.aoMudar();
  }

  Future<void> _marcarTodasLidas() async {
    try {
      await _servidor.marcarTodasLidas();
    } on Exception catch (erro) {
      _mostrarErro(erro);
      return;
    }
    if (!mounted) return;
    await _recarregar();
  }

  Future<void> _abrirNotificacao(Notificacao notificacao) async {
    final ordemId = notificacao.ordemTrabalhoId;
    final Encomenda? encomenda;
    try {
      await _servidor.marcarNotificacaoLida(notificacao.id);
      encomenda = ordemId == null
          ? null
          : await _servidor.obterEncomenda(ordemId);
    } on Exception catch (erro) {
      _mostrarErro(erro);
      return;
    }
    if (!mounted) return;
    if (encomenda != null) {
      await context.push(Rotas.detalheEncomenda, extra: encomenda);
      if (!mounted) return;
    }
    await _recarregar();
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
    return FutureBuilder<List<Notificacao>>(
      future: _futuro,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return _lista(snapshot.data!);
        } else if (snapshot.hasError) {
          return const Center(child: Text('Ocorreu um erro'));
        }
        return const Center(child: CircularProgressIndicator());
      },
    );
  }

  Widget _lista(List<Notificacao> notificacoes) {
    final porLer = notificacoes.where((n) => !n.lida).length;
    return PaginaAtualizavel(
      onRefresh: _recarregar,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Notificações',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 22,
                        color: CoresApp.textoForte,
                      ),
                    ),
                    if (porLer > 0)
                      Text(
                        porLer == 1 ? '1 não lida' : '$porLer não lidas',
                        style: const TextStyle(
                          fontSize: 12,
                          color: CoresApp.douradoEscuro,
                        ),
                      ),
                  ],
                ),
              ),
              if (porLer > 0)
                TextButton(
                  onPressed: _marcarTodasLidas,
                  child: const Text('Marcar todas como lidas'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (notificacoes.isEmpty)
            const EstadoVazio(
              mensagem: 'Sem notificações',
              icone: Icons.notifications_off_outlined,
            )
          else
            for (final notificacao in notificacoes)
              CartaoNotificacao(
                notificacao: notificacao,
                aoAbrir: _abrirNotificacao,
              ),
        ],
      ),
    );
  }
}
