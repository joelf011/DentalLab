import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/cliente/alertas/pagina_alertas.dart';
import 'package:app_mobile/cliente/conta/pagina_conta.dart';
import 'package:app_mobile/cliente/dados/servidor_cliente.dart';
import 'package:app_mobile/cliente/inicio/pagina_inicio_cliente.dart';
import 'package:app_mobile/cliente/nova_encomenda/rascunho_encomenda.dart';
import 'package:app_mobile/cliente/pedidos/pagina_pedidos.dart';
import 'package:app_mobile/cliente/widget_barra_cliente.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_barra_superior.dart';

// Vista da clínica: barra superior + barra inferior com 5 separadores
// (Início, Pedidos, Novo, Alertas, Conta).
// O separador "Novo" não muda de separador: abre a Nova encomenda por cima.
class EcraCliente extends StatefulWidget {
  const EcraCliente({super.key});

  @override
  State<EcraCliente> createState() => _EcraClienteState();
}

class _EcraClienteState extends State<EcraCliente> {
  static const _separadorPedidos = 1;
  static const _separadorNovo = 2;
  static const _separadorAlertas = 3;

  final _servidor = const ServidorCliente();
  int _indiceAtual = 0;

  // Número de notificações por ler, mostrado no sino.
  late Future<int> _futuroPorLer;

  // Muda sempre que é enviada uma encomenda. Serve de key à página Pedidos:
  // com uma key nova, a página é criada de novo e volta a pedir as
  // encomendas ao servidor (também quando o Novo foi aberto nos Pedidos).
  int _versaoPedidos = 0;

  @override
  void initState() {
    super.initState();
    _futuroPorLer = _servidor.contarNotificacoesPorLer();
    _retomarNovaEncomenda();
  }

  // Se o Android fechou a app com a Nova encomenda a meio (por exemplo, com a
  // câmara aberta), a app arranca de novo aqui: reabre a encomenda como estava.
  Future<void> _retomarNovaEncomenda() async {
    final rascunho = await RascunhoEncomenda.retomar(
      clinicaId: Sessao.atual!.clinica!.id,
    );
    if (rascunho != null && mounted) {
      await _abrirNovaEncomenda(rascunho: rascunho);
    }
  }

  // Chamado pelos Alertas quando uma notificação fica lida.
  void _atualizarSino() {
    setState(() {
      _futuroPorLer = _servidor.contarNotificacoesPorLer();
    });
  }

  void _selecionarDestino(int indice) {
    if (indice == _separadorNovo) {
      _abrirNovaEncomenda();
      return;
    }
    setState(() {
      _indiceAtual = indice;
    });
  }

  void _verPedidos() {
    _selecionarDestino(_separadorPedidos);
  }

  void _verAlertas() {
    _selecionarDestino(_separadorAlertas);
  }

  // Abre a Nova encomenda (vazia ou com o rascunho). Se foi enviada, mostra
  // os Pedidos.
  Future<void> _abrirNovaEncomenda({RascunhoEncomenda? rascunho}) async {
    final enviada = await context.push<bool>(
      Rotas.novaEncomenda,
      extra: rascunho,
    );
    if (enviada == true && mounted) {
      setState(() {
        _indiceAtual = _separadorPedidos;
        _versaoPedidos++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ecras = [
      PaginaInicioCliente(
        aoVerPedidos: _verPedidos,
        aoNovaEncomenda: _abrirNovaEncomenda,
      ),
      PaginaPedidos(key: ValueKey(_versaoPedidos)),
      const SizedBox.shrink(), // "Novo" abre por cima (_abrirNovaEncomenda)
      PaginaAlertas(aoMudar: _atualizarSino),
      PaginaConta(aoVerAlertas: _verAlertas),
    ];

    return Scaffold(
      appBar: BarraSuperior(
        nome: Sessao.atual!.clinica!.nome,
        acoes: [
          IconButton(
            tooltip: 'Alertas',
            onPressed: _verAlertas,
            icon: FutureBuilder<int>(
              future: _futuroPorLer,
              builder: (context, snapshot) {
                final porLer = snapshot.data ?? 0;
                return Badge(
                  isLabelVisible: porLer > 0,
                  label: Text('$porLer'),
                  backgroundColor: CoresApp.dourado,
                  textColor: CoresApp.textoForte,
                  child: const Icon(Icons.notifications_none_outlined),
                );
              },
            ),
          ),
        ],
      ),
      body: ecras[_indiceAtual],
      bottomNavigationBar: BarraCliente(
        indiceAtual: _indiceAtual,
        aoSelecionar: _selecionarDestino,
      ),
    );
  }
}
