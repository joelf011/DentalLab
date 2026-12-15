import 'package:flutter/material.dart';

import 'package:app_mobile/comum/tema/cores_app.dart';

// Cartão branco com contorno, usado no detalhe da encomenda, na Conta e no Perfil
// (como os cartões do protótipo). O título e o subtítulo são opcionais.
// Exemplo: CartaoSeccao(titulo: 'Detalhes Médicos', child: ...)
class CartaoSeccao extends StatelessWidget {
  const CartaoSeccao({
    super.key,
    this.titulo,
    this.subtitulo,
    required this.child,
  });

  final String? titulo;
  final String? subtitulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: CoresApp.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CoresApp.linha),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (titulo != null)
            Text(
              titulo!,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: CoresApp.textoForte,
              ),
            ),
          if (subtitulo != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                subtitulo!,
                style: const TextStyle(
                  fontSize: 12,
                  color: CoresApp.textoSuave,
                ),
              ),
            ),
          if (titulo != null || subtitulo != null) const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
