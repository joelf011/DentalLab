import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/cliente/dados/encomenda.dart';
import 'package:app_mobile/cliente/dados/servidor_cliente.dart';
import 'package:app_mobile/cliente/inicio/widget_contador.dart';
import 'package:app_mobile/cliente/pedidos/widget_cartao_encomenda.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_estado_vazio.dart';
import 'package:app_mobile/comum/widgets/widget_etiqueta_estado.dart';
import 'package:app_mobile/comum/widgets/widget_pagina_atualizavel.dart';

// Separador "Início" da clínica: contadores (Iniciar / Processamento /
// Concluído), botão "Nova Encomenda" e as 3 primeiras encomendas do servidor.
class PaginaInicioCliente extends StatefulWidget {
  const PaginaInicioCliente({
    super.key,
    required this.aoVerPedidos,
    required this.aoNovaEncomenda,
  });

  final VoidCallback aoVerPedidos;
  final VoidCallback aoNovaEncomenda;

  @override
  State<PaginaInicioCliente> createState() => _PaginaInicioClienteState();
}

class _PaginaInicioClienteState extends State<PaginaInicioCliente> {
  final _servidor = const ServidorCliente();
  late Future<List<Encomenda>> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = _servidor.obterEncomendas();
  }

  Future<void> _recarregar() async {
    final dados = await _servidor.obterEncomendas();
    if (!mounted) return;
    setState(() {
      _futuro = Future.value(dados);
    });
  }

  // Abre o detalhe com a encomenda completa (com os comentários, que não vêm na lista).
  Future<void> _abrirEncomenda(Encomenda encomenda) async {
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      final completa = await _servidor.obterEncomenda(encomenda.id);
      if (!mounted) return;
      context.push(Rotas.detalheEncomenda, extra: completa ?? encomenda);
    } on Exception catch (erro) {
      mensageiro.showSnackBar(
        SnackBar(
          content: Text(erro.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Encomenda>>(
      future: _futuro,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return _conteudo(snapshot.data!);
        } else if (snapshot.hasError) {
          return const Center(child: Text('Ocorreu um erro'));
        }
        return const Center(child: CircularProgressIndicator());
      },
    );
  }

  // Quantas encomendas têm este estado, nos textos da clínica.
  int _contar(List<Encomenda> encomendas, String estadoDaClinica) {
    return encomendas
        .where(
          (e) => textoDoEstado(e.estado, paraClinica: true) == estadoDaClinica,
        )
        .length;
  }

  Widget _conteudo(List<Encomenda> encomendas) {
    final iniciar = _contar(encomendas, 'Iniciar');
    final processamento = _contar(encomendas, 'Processamento');
    final concluido = _contar(encomendas, 'Concluído');

    return PaginaAtualizavel(
      onRefresh: _recarregar,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Bem-vindo,',
            style: TextStyle(fontSize: 13, color: CoresApp.textoSuave),
          ),
          Text(
            Sessao.atual!.clinica!.nome,
            style: const TextStyle(
              fontFamily: 'serif',
              fontSize: 22,
              color: CoresApp.textoForte,
            ),
          ),
          const SizedBox(height: 20),
          Contador(
            texto: 'Iniciar',
            valor: iniciar,
            cor: CoresApp.douradoEscuro,
            fundo: CoresApp.douradoClaro,
            aoTocar: widget.aoVerPedidos,
          ),
          Contador(
            texto: 'Processamento',
            valor: processamento,
            cor: CoresApp.info,
            fundo: CoresApp.infoClaro,
            aoTocar: widget.aoVerPedidos,
          ),
          Contador(
            texto: 'Concluído',
            valor: concluido,
            cor: CoresApp.sucesso,
            fundo: CoresApp.sucessoClaro,
            aoTocar: widget.aoVerPedidos,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Encomendas Recentes',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: CoresApp.textoForte,
                  ),
                ),
              ),
              TextButton(
                onPressed: widget.aoVerPedidos,
                style: TextButton.styleFrom(
                  foregroundColor: CoresApp.douradoEscuro,
                  textStyle: const TextStyle(fontSize: 12),
                ),
                child: const Text('Ver todos →'),
              ),
            ],
          ),
          if (encomendas.isEmpty)
            const EstadoVazio(mensagem: 'Ainda não há encomendas.')
          else
            for (final encomenda in encomendas.take(3))
              CartaoEncomenda(encomenda: encomenda, aoAbrir: _abrirEncomenda),
        ],
      ),
    );
  }
}
