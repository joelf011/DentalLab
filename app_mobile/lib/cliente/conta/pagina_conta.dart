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
import 'package:app_mobile/comum/widgets/widget_conta.dart';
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

  // As mesmas peças do Perfil do colaborador (widget_conta.dart).
  Widget _conteudo(Clinica clinica) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        CabecalhoConta(
          nome: clinica.nome,
          etiquetas: [
            const EtiquetaConta(texto: 'Clínica'),
            if (clinica.ativo)
              const EtiquetaConta(
                texto: 'Conta ativa',
                cor: CoresApp.sucesso,
                corFundo: CoresApp.sucessoClaro,
                comPonto: true,
              )
            else
              const EtiquetaConta(
                texto: 'Conta inativa',
                cor: CoresApp.erro,
                corFundo: CoresApp.erroClaro,
                comPonto: true,
              ),
          ],
        ),
        SeccaoConta(
          titulo: 'Dados da Clínica',
          inicialmenteAberta: true,
          children: [
            LinhaInformacao(etiqueta: 'NIF', valor: clinica.nif),
            LinhaInformacao(etiqueta: 'E-mail', valor: clinica.email),
            LinhaInformacao(etiqueta: 'Telefone', valor: clinica.telefone),
            LinhaInformacao(etiqueta: 'Morada', valor: clinica.moradaFaturacao),
          ],
        ),
        SeccaoConta(
          titulo: 'Faturação',
          children: [
            LinhaInformacao(etiqueta: 'NIF', valor: clinica.nif),
            LinhaInformacao(etiqueta: 'Morada', valor: clinica.moradaFaturacao),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'A faturação é gerida pelo laboratório em sistema externo.',
                style: TextStyle(fontSize: 12, color: CoresApp.textoSuave),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _pedidoAlteracao(),
        OpcaoConta(
          titulo: 'Alterar palavra-passe',
          icone: Icons.lock_outline,
          aoTocar: _alterarPalavraPasse,
        ),
        OpcaoConta(
          titulo: 'Notificações',
          icone: Icons.notifications_none_outlined,
          aoTocar: widget.aoVerAlertas,
        ),
        const SizedBox(height: 4),
        BotaoTerminarSessao(aoTocar: _terminarSessao),
        const RodapeConta(),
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
        return OpcaoConta(
          titulo: 'Pedir alteração dos dados',
          icone: Icons.edit_outlined,
          subtitulo: pedido == null ? null : _estadoPedido(pedido),
          ativa: !pendente,
          aoTocar: _pedirAlteracaoDados,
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
