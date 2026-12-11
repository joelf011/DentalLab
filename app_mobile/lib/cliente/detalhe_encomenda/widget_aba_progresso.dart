import 'package:flutter/material.dart';

import 'package:app_mobile/cliente/dados/encomenda.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_cartao_seccao.dart';
import 'package:app_mobile/comum/widgets/widget_etiqueta_estado.dart';

// Aba "Progresso": avanço da encomenda a partir do estado da ordem.
// A clínica não vê as etapas, que são internas do laboratório.
class AbaProgresso extends StatelessWidget {
  const AbaProgresso({super.key, required this.encomenda});

  final Encomenda encomenda;

  int _percentagem() {
    return switch (encomenda.estado) {
      'Em avaliação' => 10,
      'Por iniciar' => 25,
      'Em processamento' || 'Em espera' => 50,
      'Em prova' => 75,
      'Concluído' || 'Entregue' => 100,
      _ => 0,
    };
  }

  @override
  Widget build(BuildContext context) {
    final percentagem = _percentagem();
    const legenda = TextStyle(fontSize: 12, color: CoresApp.textoSuave);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CartaoSeccao(
          titulo: 'Progresso da Encomenda',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'ESTADO ATUAL',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.6,
                  color: CoresApp.textoSuave,
                ),
              ),
              const SizedBox(height: 6),
              // "Processamento 50%": a percentagem em dourado, como no protótipo
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: textoDoEstado(encomenda.estado, paraClinica: true),
                    ),
                    TextSpan(
                      text: ' $percentagem%',
                      style: const TextStyle(color: CoresApp.douradoEscuro),
                    ),
                  ],
                ),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  color: CoresApp.textoForte,
                ),
              ),
              const SizedBox(height: 20),
              LinearProgressIndicator(
                value: percentagem / 100,
                minHeight: 10,
                borderRadius: BorderRadius.circular(8),
                backgroundColor: CoresApp.linha,
                color: CoresApp.dourado,
              ),
              const SizedBox(height: 10),
              const Row(
                children: [
                  Expanded(child: Text('Encomenda recebida', style: legenda)),
                  Text('Conclusão', style: legenda),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
