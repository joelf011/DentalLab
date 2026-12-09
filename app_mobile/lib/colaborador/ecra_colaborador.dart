import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/autenticacao/dados/servidor_autenticacao.dart';
import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/colaborador/dados/fotos_pendentes.dart';
import 'package:app_mobile/colaborador/inicio/pagina_inicio_colaborador.dart';
import 'package:app_mobile/colaborador/perfil/pagina_perfil.dart';
import 'package:app_mobile/colaborador/trabalhos/pagina_disponiveis.dart';
import 'package:app_mobile/colaborador/trabalhos/pagina_os_meus.dart';
import 'package:app_mobile/colaborador/widget_barra_colaborador.dart';
import 'package:app_mobile/comum/widgets/widget_barra_superior.dart';

// Vista do colaborador (o administrador também entra aqui):
// barra superior + barra inferior com 4 separadores
// (Início, Disponíveis, Os Meus, Perfil).
// "Prazos" não tem separador: abre por cima (Rotas.prazos).
class EcraColaborador extends StatefulWidget {
  const EcraColaborador({super.key});

  @override
  State<EcraColaborador> createState() => _EcraColaboradorState();
}

class _EcraColaboradorState extends State<EcraColaborador> {
  static const _separadorOsMeus = 2;

  int _indiceAtual = 0;
  late final AppLifecycleListener _ciclo;

  // As fotografias guardadas no telemóvel que ainda não chegaram à API são
  // enviadas ao abrir esta vista e sempre que a app volta a aparecer.
  @override
  void initState() {
    super.initState();
    FotosPendentes.enviar();
    _ciclo = AppLifecycleListener(onResume: FotosPendentes.enviar);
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

  // Esquece quem entrou e apaga o token guardado no telemóvel.
  Future<void> _sair() async {
    await const ServidorAutenticacao().terminarSessao();
    if (!mounted) return;
    context.go(Rotas.login);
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
        acoes: [TextButton(onPressed: _sair, child: const Text('Sair'))],
      ),
      body: ecras[_indiceAtual],
      bottomNavigationBar: BarraColaborador(
        indiceAtual: _indiceAtual,
        aoSelecionar: _selecionarDestino,
      ),
    );
  }
}
