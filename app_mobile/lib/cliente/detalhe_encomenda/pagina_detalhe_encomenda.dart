import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:app_mobile/cliente/dados/encomenda.dart';
import 'package:app_mobile/cliente/dados/servidor_cliente.dart';
import 'package:app_mobile/cliente/detalhe_encomenda/widget_aba_historico.dart';
import 'package:app_mobile/cliente/detalhe_encomenda/widget_aba_mensagens.dart';
import 'package:app_mobile/cliente/detalhe_encomenda/widget_aba_progresso.dart';
import 'package:app_mobile/cliente/detalhe_encomenda/widget_aba_resumo.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_etiqueta_estado.dart';
import 'package:app_mobile/comum/widgets/widget_etiqueta_prazo.dart';
import 'package:app_mobile/comum/widgets/widget_pagina_atualizavel.dart';

// Detalhe de uma encomenda da clínica, com 4 abas:
// Resumo · Progresso · Informação (comentários) · Histórico.
class PaginaDetalheEncomenda extends StatefulWidget {
  const PaginaDetalheEncomenda({super.key, required this.encomenda});

  final Encomenda encomenda;

  @override
  State<PaginaDetalheEncomenda> createState() => _PaginaDetalheEncomendaState();
}

class _PaginaDetalheEncomendaState extends State<PaginaDetalheEncomenda> {
  final _servidor = const ServidorCliente();
  late Encomenda _encomenda;

  @override
  void initState() {
    super.initState();
    _encomenda = widget.encomenda;
  }

  Future<void> _recarregarEncomenda() async {
    final atualizada = await _servidor.obterEncomenda(_encomenda.id);
    if (!mounted) return;
    if (atualizada != null) {
      setState(() {
        _encomenda = atualizada;
      });
    }
  }

  void _voltar() {
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final encomenda = _encomenda;
    final prazo = encomenda.prazoEntrega;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: CoresApp.fundo,
        appBar: AppBar(
          backgroundColor: CoresApp.superficie,
          surfaceTintColor: CoresApp.superficie,
          scrolledUnderElevation: 0,
          leading: IconButton(
            tooltip: 'Voltar às encomendas',
            onPressed: _voltar,
            icon: const Icon(Icons.arrow_back),
          ),
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Encomenda n.º ${encomenda.id}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: CoresApp.textoSuave,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                encomenda.resumoTrabalhos,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: CoresApp.textoForte,
                ),
              ),
            ],
          ),
          actions: [
            if (prazo != null)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: EtiquetaPrazo(prazo: prazo, estado: encomenda.estado),
              ),
          ],
        ),
        body: Column(
          children: [
            _Cabecalho(encomenda: encomenda),
            Expanded(
              child: TabBarView(
                children: [
                  PaginaAtualizavel(
                    onRefresh: _recarregarEncomenda,
                    child: AbaResumo(encomenda: encomenda),
                  ),
                  PaginaAtualizavel(
                    onRefresh: _recarregarEncomenda,
                    child: AbaProgresso(encomenda: encomenda),
                  ),
                  PaginaAtualizavel(
                    onRefresh: _recarregarEncomenda,
                    child: AbaMensagens(encomenda: encomenda),
                  ),
                  PaginaAtualizavel(
                    onRefresh: _recarregarEncomenda,
                    child: AbaHistorico(encomenda: encomenda),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Parte branca de cima: estado e identificação do paciente, e as abas.
class _Cabecalho extends StatelessWidget {
  const _Cabecalho({required this.encomenda});

  final Encomenda encomenda;

  @override
  Widget build(BuildContext context) {
    // Sem identificação do paciente, mostra o médico.
    final identificacao = encomenda.paciente ?? encomenda.medico;
    return Material(
      color: CoresApp.superficie,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(height: 1, color: CoresApp.linha),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                EtiquetaEstado(estado: encomenda.estado, paraClinica: true),
                const SizedBox(width: 12),
                const Icon(
                  Icons.person_outline,
                  size: 16,
                  color: CoresApp.textoSuave,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    identificacao,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: CoresApp.textoSuave,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: CoresApp.douradoEscuro,
            unselectedLabelColor: CoresApp.textoSuave,
            labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            unselectedLabelStyle: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            indicatorSize: TabBarIndicatorSize.label,
            indicator: UnderlineTabIndicator(
              borderSide: BorderSide(color: CoresApp.dourado, width: 2),
            ),
            dividerColor: CoresApp.linha,
            tabs: [
              Tab(text: 'Resumo'),
              Tab(text: 'Progresso'),
              Tab(text: 'Informação'),
              Tab(text: 'Histórico'),
            ],
          ),
        ],
      ),
    );
  }
}
