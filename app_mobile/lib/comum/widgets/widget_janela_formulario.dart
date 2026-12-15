import 'package:flutter/material.dart';

import 'package:app_mobile/comum/tema/cores_app.dart';

// Conteúdo de uma janela de baixo com um formulário (Alterar palavra-passe,
// Pedir alteração dos dados): título, aviso, campos, erro e os botões
// "Cancelar" e o principal. O fundo branco e a pega vêm do tema.
class JanelaFormulario extends StatelessWidget {
  const JanelaFormulario({
    super.key,
    required this.formulario,
    required this.titulo,
    this.aviso,
    required this.campos,
    this.erro,
    required this.textoBotao,
    required this.textoOcupado,
    required this.ocupado,
    required this.aoConfirmar,
    required this.aoFechar,
  });

  final GlobalKey<FormState> formulario;
  final String titulo;
  final String? aviso; // ex.: quando é que os dados mudam
  final List<Widget> campos;
  final String? erro; // a mensagem da API, se correu mal
  final String textoBotao; // ex.: Guardar
  final String textoOcupado; // ex.: A guardar...
  final bool ocupado; // a guardar ou a enviar
  final VoidCallback aoConfirmar;
  final VoidCallback aoFechar;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        // viewInsets: sobe a janela quando o teclado abre
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: formulario,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        titulo,
                        style: const TextStyle(
                          fontFamily: 'serif',
                          fontSize: 20,
                          color: CoresApp.textoForte,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar',
                      onPressed: aoFechar,
                      icon: const Icon(Icons.close, color: CoresApp.textoSuave),
                    ),
                  ],
                ),
                if (aviso != null) ...[
                  const SizedBox(height: 12),
                  _Caixa(
                    texto: aviso!,
                    icone: Icons.info_outline,
                    cor: CoresApp.douradoEscuro,
                    fundo: CoresApp.douradoClaro,
                  ),
                ],
                const SizedBox(height: 20),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: campos,
                ),
                if (erro != null) ...[
                  const SizedBox(height: 16),
                  _Caixa(
                    texto: erro!,
                    icone: Icons.error_outline,
                    cor: CoresApp.erro,
                    fundo: CoresApp.erroClaro,
                  ),
                ],
                const SizedBox(height: 24),
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: ocupado ? null : aoFechar,
                        // Do mesmo feitio do botão principal (cantos de 12)
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: CoresApp.linha),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Cancelar'),
                      ),
                    ),
                    Expanded(
                      child: FilledButton(
                        onPressed: ocupado ? null : aoConfirmar,
                        child: Text(ocupado ? textoOcupado : textoBotao),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Caixa de aviso ou de erro, como as do detalhe da encomenda.
class _Caixa extends StatelessWidget {
  const _Caixa({
    required this.texto,
    required this.icone,
    required this.cor,
    required this.fundo,
  });

  final String texto;
  final IconData icone;
  final Color cor;
  final Color fundo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cor.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Icon(icone, size: 18, color: cor),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(fontSize: 13, height: 1.4, color: cor),
            ),
          ),
        ],
      ),
    );
  }
}
