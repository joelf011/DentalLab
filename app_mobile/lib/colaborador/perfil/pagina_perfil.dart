import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/autenticacao/dados/servidor_autenticacao.dart';
import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/autenticacao/janela_palavra_passe.dart';
import 'package:app_mobile/comum/widgets/widget_conta.dart';
import 'package:app_mobile/comum/widgets/widget_linha_informacao.dart';

// Separador "Perfil" do colaborador (e do administrador):
// nome, cargo e e-mail de quem tem sessão, alterar a palavra-passe
// e terminar sessão. Usa as mesmas peças da Conta da clínica (widget_conta.dart).
class PaginaPerfil extends StatefulWidget {
  const PaginaPerfil({super.key});

  @override
  State<PaginaPerfil> createState() => _PaginaPerfilState();
}

class _PaginaPerfilState extends State<PaginaPerfil> {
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
    final sessao = Sessao.atual!;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        CabecalhoConta(
          nome: sessao.nome,
          etiquetas: [EtiquetaConta(texto: sessao.cargo)],
        ),
        SeccaoConta(
          titulo: 'Dados da Conta',
          inicialmenteAberta: true,
          children: [
            LinhaInformacao(etiqueta: 'E-mail', valor: sessao.email),
            LinhaInformacao(etiqueta: 'Cargo', valor: sessao.cargo),
          ],
        ),
        const SizedBox(height: 4),
        OpcaoConta(
          titulo: 'Alterar palavra-passe',
          icone: Icons.lock_outline,
          aoTocar: _alterarPalavraPasse,
        ),
        const SizedBox(height: 4),
        BotaoTerminarSessao(aoTocar: _terminarSessao),
        const RodapeConta(),
      ],
    );
  }
}
