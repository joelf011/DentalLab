import 'package:flutter/material.dart';

import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_avatar.dart';
import 'package:app_mobile/comum/widgets/widget_cartao_seccao.dart';

// Peças das páginas Conta (clínica) e Perfil (colaborador e administrador).
// As duas páginas usam as mesmas peças, para terem o mesmo aspeto;
// muda só o que cada uma mostra.

// Cartão de cima: iniciais, nome e etiquetas (cargo, estado da conta).
// Exemplo: CabecalhoConta(nome: sessao.nome, etiquetas: [EtiquetaConta(texto: sessao.cargo)])
class CabecalhoConta extends StatelessWidget {
  const CabecalhoConta({
    super.key,
    required this.nome,
    this.etiquetas = const [],
  });

  final String nome;
  final List<Widget> etiquetas;

  @override
  Widget build(BuildContext context) {
    return CartaoSeccao(
      child: Row(
        children: [
          Avatar(nome: nome),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nome,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: CoresApp.textoForte,
                  ),
                ),
                if (etiquetas.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 6, children: etiquetas),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Etiqueta pequena do cabeçalho. Por omissão é dourada (cargo);
// com comPonto e as cores de sucesso/erro, mostra o estado da conta.
class EtiquetaConta extends StatelessWidget {
  const EtiquetaConta({
    super.key,
    required this.texto,
    this.cor = CoresApp.douradoEscuro,
    this.corFundo = CoresApp.douradoClaro,
    this.comPonto = false,
  });

  final String texto;
  final Color cor;
  final Color corFundo;
  final bool comPonto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: corFundo,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (comPonto) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            texto,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: cor,
            ),
          ),
        ],
      ),
    );
  }
}

// Secção que abre e fecha (com "+" e "−", como no protótipo),
// com as linhas separadas por traços.
class SeccaoConta extends StatefulWidget {
  const SeccaoConta({
    super.key,
    required this.titulo,
    required this.children,
    this.inicialmenteAberta = false,
  });

  final String titulo;
  final List<Widget> children;
  final bool inicialmenteAberta;

  @override
  State<SeccaoConta> createState() => _SeccaoContaState();
}

class _SeccaoContaState extends State<SeccaoConta> {
  late bool _aberta;

  @override
  void initState() {
    super.initState();
    _aberta = widget.inicialmenteAberta;
  }

  void _mudou(bool aberta) {
    setState(() {
      _aberta = aberta;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: CoresApp.superficie,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: CoresApp.linha),
        ),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          initiallyExpanded: widget.inicialmenteAberta,
          onExpansionChanged: _mudou,
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 20),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          title: Text(
            widget.titulo,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: CoresApp.textoForte,
            ),
          ),
          trailing: Icon(
            _aberta ? Icons.remove : Icons.add,
            size: 20,
            color: CoresApp.douradoEscuro,
          ),
          children: [
            for (final linha in widget.children) ...[
              const Divider(height: 1, color: CoresApp.linha),
              linha,
            ],
          ],
        ),
      ),
    );
  }
}

// Uma opção da conta, que abre outra coisa (seta à direita).
// ativa: false deixa-a cinzenta e sem toque (ex.: pedido à espera).
class OpcaoConta extends StatelessWidget {
  const OpcaoConta({
    super.key,
    required this.titulo,
    required this.icone,
    required this.aoTocar,
    this.subtitulo,
    this.ativa = true,
  });

  final String titulo;
  final IconData icone;
  final VoidCallback aoTocar;
  final Widget? subtitulo;
  final bool ativa;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: CoresApp.superficie,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: CoresApp.linha),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          enabled: ativa,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 4,
          ),
          leading: Icon(
            icone,
            color: ativa ? CoresApp.douradoEscuro : CoresApp.textoSuave,
          ),
          title: Text(
            titulo,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
          ),
          subtitle: subtitulo,
          trailing: const Icon(Icons.chevron_right, color: CoresApp.textoSuave),
          onTap: aoTocar,
        ),
      ),
    );
  }
}

// Botão "Terminar sessão", a vermelho claro, a toda a largura.
class BotaoTerminarSessao extends StatelessWidget {
  const BotaoTerminarSessao({super.key, required this.aoTocar});

  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: aoTocar,
      style: OutlinedButton.styleFrom(
        backgroundColor: CoresApp.erroClaro,
        foregroundColor: CoresApp.erro,
        side: BorderSide(color: CoresApp.erro.withValues(alpha: 0.3)),
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      icon: const Icon(Icons.logout, size: 20),
      label: const Text('Terminar sessão'),
    );
  }
}

// Linha do fim da página, com o nome do laboratório.
class RodapeConta extends StatelessWidget {
  const RodapeConta({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 20),
      child: Text(
        'Laboratório Catarina Domingos · v1.0',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11, color: CoresApp.textoSuave),
      ),
    );
  }
}
