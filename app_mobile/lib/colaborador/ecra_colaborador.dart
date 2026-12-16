import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/colaborador/dados/fotos_pendentes.dart';
import 'package:app_mobile/colaborador/dados/rascunho_fotografia.dart';
import 'package:app_mobile/colaborador/dados/servidor_colaborador.dart';
import 'package:app_mobile/colaborador/dados/trabalho.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/janela_fotografia.dart';
import 'package:app_mobile/colaborador/inicio/pagina_inicio_colaborador.dart';
import 'package:app_mobile/colaborador/perfil/pagina_perfil.dart';
import 'package:app_mobile/colaborador/trabalhos/pagina_disponiveis.dart';
import 'package:app_mobile/colaborador/trabalhos/pagina_os_meus.dart';
import 'package:app_mobile/colaborador/widget_barra_colaborador.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_barra_superior.dart';

// Vista do colaborador (o administrador também entra aqui):
// barra superior + barra inferior com 4 separadores
// (Início, Disponíveis, Os Meus, Perfil).
// "Prazos" não tem separador: abre por cima (Rotas.prazos).
// O sino da barra de cima abre as notificações (Rotas.notificacoes).
// Para sair: "Terminar sessão" no Perfil.
class EcraColaborador extends StatefulWidget {
  const EcraColaborador({super.key});

  @override
  State<EcraColaborador> createState() => _EcraColaboradorState();
}

class _EcraColaboradorState extends State<EcraColaborador> {
  static const _separadorOsMeus = 2;

  final _servidor = const ServidorColaborador();
  int _indiceAtual = 0;
  late final AppLifecycleListener _ciclo;
  // Número de notificações por ler (no sino).
  late Future<int> _futuroPorLer;

  // As fotografias guardadas no telemóvel que ainda não chegaram à API são
  // enviadas ao abrir esta vista e sempre que a app volta a aparecer.
  // O número do sino também volta a ser pedido quando a app volta a aparecer.
  @override
  void initState() {
    super.initState();
    FotosPendentes.enviar();
    _futuroPorLer = _servidor.contarNotificacoesPorLer();
    _ciclo = AppLifecycleListener(onResume: _aoVoltar);
    _retomarFotografia();
  }

  // Se o Android fechou a app com a câmara ou a galeria abertas por cima da
  // janela "Adicionar Fotografia", a app arranca de novo aqui: volta a "Os
  // Meus" ou ao detalhe do trabalho e reabre a janela com a fotografia tirada.
  Future<void> _retomarFotografia() async {
    final rascunho = await RascunhoFotografia.retomar(
      utilizadorId: Sessao.atual!.id,
    );
    if (rascunho == null) return;
    final fotografia = await RascunhoFotografia.fotografiaPerdida();
    final Trabalho trabalho;
    try {
      trabalho = await _servidor.obterTrabalho(rascunho.trabalhoId);
    } on Exception {
      return;
    }
    if (!mounted) return;
    if (rascunho.emOsMeus) {
      _verOsMeus();
    } else {
      context.push(Rotas.detalheTrabalho, extra: trabalho);
      // Espera que o detalhe apareça, para a janela abrir por cima dele.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    await mostrarJanelaFotografia(
      context,
      trabalho,
      emOsMeus: rascunho.emOsMeus,
      fotografia: fotografia,
      descricao: rascunho.descricao,
    );
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  void _selecionarDestino(int indice) {
    setState(() {
      _indiceAtual = indice;
    });
  }

  void _verOsMeus() {
    _selecionarDestino(_separadorOsMeus);
  }

  void _aoVoltar() {
    FotosPendentes.enviar();
    _atualizarSino();
  }

  void _atualizarSino() {
    setState(() {
      _futuroPorLer = _servidor.contarNotificacoesPorLer();
    });
  }

  // Ao voltar das notificações, o número do sino pode ter mudado.
  Future<void> _verNotificacoes() async {
    await context.push(Rotas.notificacoes);
    if (!mounted) return;
    _atualizarSino();
  }

  @override
  Widget build(BuildContext context) {
    final ecras = [
      PaginaInicioColaborador(aoVerOsMeus: _verOsMeus),
      const PaginaDisponiveis(),
      const PaginaOsMeus(),
      const PaginaPerfil(),
    ];

    return Scaffold(
      appBar: BarraSuperior(
        nome: Sessao.atual!.nome,
        acoes: [
          IconButton(
            tooltip: 'Notificações',
            onPressed: _verNotificacoes,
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
      bottomNavigationBar: BarraColaborador(
        indiceAtual: _indiceAtual,
        aoSelecionar: _selecionarDestino,
      ),
    );
  }
}
