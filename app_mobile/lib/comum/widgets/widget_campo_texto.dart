import 'package:flutter/material.dart';

import 'package:app_mobile/comum/tema/cores_app.dart';

// Campo de texto com a etiqueta por cima, como nos formulários do protótipo.
// O controlador é criado no initState e libertado no dispose de quem o usa.
// Com oculto: true (palavras-passe), o texto aparece escondido e o botão do olho
// à direita mostra-o ou volta a escondê-lo.
class CampoTexto extends StatefulWidget {
  const CampoTexto({
    super.key,
    required this.etiqueta,
    required this.controlador,
    this.dica,
    this.teclado,
    this.oculto = false,
    this.linhas = 1,
    this.validador,
    this.aoSubmeter,
  });

  final String etiqueta;
  final TextEditingController controlador;
  final String? dica;
  final TextInputType? teclado;
  final bool oculto;
  final int linhas;
  final FormFieldValidator<String>? validador;
  final ValueChanged<String>? aoSubmeter;

  @override
  State<CampoTexto> createState() => _CampoTextoState();
}

class _CampoTextoState extends State<CampoTexto> {
  // true enquanto a palavra-passe está à vista (carregou no olho)
  bool _visivel = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EtiquetaCampo(widget.etiqueta),
        const SizedBox(height: 8),
        TextFormField(
          controller: widget.controlador,
          keyboardType: widget.teclado,
          obscureText: widget.oculto && !_visivel,
          // Numa palavra-passe, o teclado não sugere nem corrige palavras
          autocorrect: !widget.oculto,
          enableSuggestions: !widget.oculto,
          maxLines: widget.linhas,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          validator: widget.validador,
          onFieldSubmitted: widget.aoSubmeter,
          decoration: InputDecoration(
            hintText: widget.dica,
            suffixIcon: widget.oculto ? _botaoOlho() : null,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: CoresApp.linha),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: CoresApp.dourado),
            ),
          ),
        ),
      ],
    );
  }

  // O botão do olho: mostra ou esconde a palavra-passe
  Widget _botaoOlho() {
    return IconButton(
      tooltip: _visivel
          ? 'Esconder a palavra-passe'
          : 'Mostrar a palavra-passe',
      icon: Icon(
        _visivel ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        color: CoresApp.textoSuave,
      ),
      onPressed: () => setState(() => _visivel = !_visivel),
    );
  }
}

// Etiqueta por cima de um campo: em maiúsculas e cinzenta, como no protótipo e no site.
// Usada pelo CampoTexto e pelos campos de escolha (listas e datas), para ficarem iguais.
// Exemplo: EtiquetaCampo('Próxima consulta')
class EtiquetaCampo extends StatelessWidget {
  const EtiquetaCampo(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Text(
      texto.toUpperCase(),
      style: const TextStyle(
        fontSize: 12,
        letterSpacing: 1.1,
        color: CoresApp.textoSuave,
      ),
    );
  }
}
