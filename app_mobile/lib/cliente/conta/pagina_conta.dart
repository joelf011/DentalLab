import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/autenticacao/dados/servidor_autenticacao.dart';
import 'package:app_mobile/autenticacao/janela_palavra_passe.dart';
import 'package:app_mobile/cliente/conta/janela_alteracao_dados.dart';
import 'package:app_mobile/cliente/dados/clinica.dart';
import 'package:app_mobile/cliente/dados/pedido_alteracao.dart';
import 'package:app_mobile/cliente/dados/servidor_cliente.dart';
import 'package:app_mobile/comum/formatar_datas.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_avatar.dart';
import 'package:app_mobile/comum/widgets/widget_linha_informacao.dart';

// Separador "Conta" da clínica: dados da clínica e faturação,
// pedir alteração dos dados, alterar a palavra-passe, ver as notificações
// e terminar sessão.
// aoVerAlertas: o EcraCliente muda para o separador Alertas.
class PaginaConta extends StatefulWidget {
  const PaginaConta({super.key, required this.aoVerAlertas});

  final VoidCallback aoVerAlertas;

  @override
  State<PaginaConta> createState() => _PaginaContaState();
}

class _PaginaContaState extends State<PaginaConta> {
  final _servidor = const ServidorCliente();
  late Future<Clinica> _futuro;
  // O último pedido de alteração dos dados (null se nunca houve nenhum).
  late Future<PedidoAlteracao?> _futuroPedido;

  @override
  void initState() {
    super.initState();
    _futuro = _servidor.obterClinica();
    _futuroPedido = _servidor.obterUltimoPedidoAlteracao();
  }

  // Abre a janela com os dados atuais da clínica. Se o pedido foi enviado,
  // volta a pedir o último pedido, para mostrar que está à espera.
  Future<void> _pedirAlteracaoDados() async {
    final clinica = await _futuro;
    if (!mounted) return;
    final enviado = await mostrarJanelaAlteracaoDados(context, clinica);
    if (enviado == true && mounted) {
      setState(() {
        _futuroPedido = _servidor.obterUltimoPedidoAlteracao();
      });
    }
  }

  void _alterarPalavraPasse() {
    mostrarJanelaPalavraPasse(context);
  }

  // Esquece quem entrou e apaga o token guardado no telemóvel.
  Future<void> _terminarSessao() async {
    await const ServidorAutenticacao().terminarSessao();
    if (!mounted) return;
    context.go(Rotas.login);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Clinica>(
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

  Widget _conteudo(Clinica clinica) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Avatar(nome: clinica.nome),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    clinica.nome,
                    style: const TextStyle(
                      fontFamily: 'serif',
                      fontSize: 18,
                      color: CoresApp.textoForte,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    clinica.ativo ? 'Conta ativa' : 'Conta inativa',
                    style: TextStyle(
                      fontSize: 12,
                      color: clinica.ativo ? CoresApp.sucesso : CoresApp.erro,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Card(
          child: ExpansionTile(
            initiallyExpanded: true,
            title: const Text('Dados da Clínica'),
            childrenPadding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              LinhaInformacao(etiqueta: 'NIF', valor: clinica.nif),
              LinhaInformacao(etiqueta: 'E-mail', valor: clinica.email),
              LinhaInformacao(etiqueta: 'Telefone', valor: clinica.telefone),
              LinhaInformacao(
                etiqueta: 'Morada',
                valor: clinica.moradaFaturacao,
              ),
            ],
          ),
        ),
        Card(
          child: ExpansionTile(
            title: const Text('Faturação'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              LinhaInformacao(etiqueta: 'NIF', valor: clinica.nif),
              LinhaInformacao(
                etiqueta: 'Morada',
                valor: clinica.moradaFaturacao,
              ),
              const Text(
                'A faturação é gerida pelo laboratório em sistema externo.',
                style: TextStyle(fontSize: 12, color: CoresApp.textoSuave),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _pedidoAlteracao(),
        Card(
          child: ListTile(
            title: const Text('Alterar palavra-passe'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _alterarPalavraPasse,
          ),
        ),
        Card(
          child: ListTile(
            title: const Text('Notificações'),
            trailing: const Icon(Icons.chevron_right),
            onTap: widget.aoVerAlertas,
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _terminarSessao,
          style: OutlinedButton.styleFrom(
            foregroundColor: CoresApp.erro,
            side: const BorderSide(color: CoresApp.erro),
          ),
          icon: const Icon(Icons.logout),
          label: const Text('Terminar sessão'),
        ),
        const SizedBox(height: 24),
        const Text(
          'Laboratório Catarina Domingos · v1.0',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: CoresApp.textoSuave),
        ),
      ],
    );
  }

  // "Pedir alteração dos dados", com o estado do último pedido por baixo.
  // Com um pedido à espera, não se pode fazer outro.
  Widget _pedidoAlteracao() {
    return FutureBuilder<PedidoAlteracao?>(
      future: _futuroPedido,
      builder: (context, snapshot) {
        final pedido = snapshot.data;
        final pendente = pedido != null && pedido.estado == 'pendente';
        return Card(
          child: ListTile(
            title: const Text('Pedir alteração dos dados'),
            subtitle: pedido == null ? null : _estadoPedido(pedido),
            trailing: const Icon(Icons.chevron_right),
            enabled: !pendente,
            onTap: _pedirAlteracaoDados,
          ),
        );
      },
    );
  }

  // Pendente: a data do pedido. Rejeitado: o motivo. Aprovado: nada
  // (os dados novos já aparecem em cima).
  Widget? _estadoPedido(PedidoAlteracao pedido) {
    if (pedido.estado == 'pendente') {
      return Text(
        'Pedido enviado a ${dataCompleta(pedido.dataPedido)}. '
        'Aguarda a aprovação do laboratório.',
        style: const TextStyle(fontSize: 12, color: CoresApp.douradoEscuro),
      );
    }
    if (pedido.estado == 'rejeitado') {
      return Text(
        'O último pedido foi rejeitado: ${pedido.motivoRejeicao ?? ''}',
        style: const TextStyle(fontSize: 12, color: CoresApp.erro),
      );
    }
    return null;
  }
}
