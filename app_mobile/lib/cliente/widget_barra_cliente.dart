import 'package:flutter/material.dart';

import 'package:app_mobile/comum/tema/cores_app.dart';

// Barra inferior da clínica, com 5 separadores (NavigationBar).
// O do meio, "Novo", é um botão dourado em destaque (como no protótipo):
// não muda de separador, abre a Nova encomenda.
class BarraCliente extends StatelessWidget {
  const BarraCliente({
    super.key,
    required this.indiceAtual,
    required this.aoSelecionar,
  });

  // Posição do "Novo" na barra.
  static const indiceNovo = 2;

  final int indiceAtual;
  final ValueChanged<int> aoSelecionar;

  void _novo() {
    aoSelecionar(indiceNovo);
  }

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: indiceAtual,
      onDestinationSelected: aoSelecionar,
      backgroundColor: CoresApp.superficie,
      indicatorColor: CoresApp.douradoClaro,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: [
        const NavigationDestination(
          icon: Icon(Icons.grid_view_outlined),
          selectedIcon: Icon(Icons.grid_view),
          label: 'Início',
        ),
        const NavigationDestination(
          icon: Icon(Icons.inventory_2_outlined),
          selectedIcon: Icon(Icons.inventory_2),
          label: 'Pedidos',
        ),
        _BotaoNovo(aoTocar: _novo),
        const NavigationDestination(
          icon: Icon(Icons.notifications_none_outlined),
          selectedIcon: Icon(Icons.notifications),
          label: 'Alertas',
        ),
        const NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person),
          label: 'Conta',
        ),
      ],
    );
  }
}

// Botão "Novo": dourado, com o "+" e o texto lá dentro.
class _BotaoNovo extends StatelessWidget {
  const _BotaoNovo({required this.aoTocar});

  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Tooltip(
          message: 'Nova encomenda',
          child: Material(
            color: CoresApp.dourado,
            borderRadius: BorderRadius.circular(12),
            elevation: 2,
            shadowColor: CoresApp.dourado.withValues(alpha: 0.4),
            child: InkWell(
              onTap: aoTocar,
              borderRadius: BorderRadius.circular(12),
              // Até 72 de largura; num telemóvel estreito encolhe com a barra
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 72),
                child: const SizedBox(
                  width: double.infinity,
                  height: 56,
                  // Com letra grande (acessibilidade) reduz em vez de cortar
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add, size: 24, color: CoresApp.textoForte),
                        SizedBox(height: 2),
                        Text(
                          'Novo',
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: CoresApp.textoForte,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
