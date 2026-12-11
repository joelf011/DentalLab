import 'package:flutter/material.dart';

import 'package:app_mobile/cliente/dados/encomenda.dart';
import 'package:app_mobile/comum/formatar_datas.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_cartao_seccao.dart';

// Aba "Histórico": momentos da encomenda numerados, do primeiro ao mais recente,
// ligados por uma linha (no protótipo a linha é horizontal; no telemóvel, vertical).
class AbaHistorico extends StatelessWidget {
  const AbaHistorico({super.key, required this.encomenda});

  final Encomenda encomenda;

  @override
  Widget build(BuildContext context) {
    final eventos = encomenda.historico;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CartaoSeccao(
          titulo: 'Histórico da Encomenda',
          subtitulo: 'Do primeiro ao mais recente · siga a numeração.',
          child: Column(
            children: [
              for (final (indice, evento) in eventos.indexed)
                _Momento(
                  numero: indice + 1,
                  evento: evento,
                  ultimo: indice == eventos.length - 1,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// Um momento: o número num círculo dourado e um cartão com o que aconteceu.
class _Momento extends StatelessWidget {
  const _Momento({
    required this.numero,
    required this.evento,
    required this.ultimo,
  });

  final int numero;
  final EventoEncomenda evento;
  final bool ultimo;

  static const _circulo = 32.0;

  @override
  Widget build(BuildContext context) {
    // IntrinsicHeight: a linha vertical estica até ao momento seguinte
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: _circulo,
            child: Column(
              children: [
                Container(
                  width: _circulo,
                  height: _circulo,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: CoresApp.superficie,
                    border: Border.all(color: CoresApp.dourado, width: 1.5),
                  ),
                  child: Text(
                    '$numero',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: CoresApp.douradoEscuro,
                    ),
                  ),
                ),
                if (!ultimo)
                  Expanded(
                    child: Container(width: 1.5, color: CoresApp.dourado),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: ultimo ? 0 : 12),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: CoresApp.superficie,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: CoresApp.linha),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      evento.descricao,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: CoresApp.textoForte,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dataHora(evento.data),
                      style: const TextStyle(
                        fontSize: 12,
                        color: CoresApp.textoSuave,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
