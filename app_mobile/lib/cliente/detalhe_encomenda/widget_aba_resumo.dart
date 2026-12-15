import 'package:flutter/material.dart';

import 'package:app_mobile/cliente/dados/encomenda.dart';
import 'package:app_mobile/comum/formatar_datas.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_cartao_seccao.dart';
import 'package:app_mobile/comum/widgets/widget_etiqueta_natureza.dart';
import 'package:app_mobile/comum/widgets/widget_odontograma.dart';

// Aba "Resumo": dados da encomenda (natureza, paciente e médico) e os seus trabalhos.
class AbaResumo extends StatelessWidget {
  const AbaResumo({super.key, required this.encomenda});

  final Encomenda encomenda;

  String? _textoSexo() {
    return switch (encomenda.sexoPaciente) {
      'M' => 'Masculino',
      'F' => 'Feminino',
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final idade = encomenda.idadePaciente;
    final prazo = encomenda.prazoEntrega;
    final consulta = encomenda.dataProximaConsulta;
    final motivo = encomenda.motivoRejeicao ?? encomenda.motivoEspera;
    final observacoes = encomenda.observacoes;
    final trabalhos = encomenda.trabalhos;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (motivo != null)
          _CaixaMotivo(estado: encomenda.estado, motivo: motivo),
        CartaoSeccao(
          titulo: 'Detalhes Médicos',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              _ParDeCampos(
                _Campo(etiqueta: 'Médico', valor: encomenda.medico),
                _Campo(
                  etiqueta: 'Identificação',
                  valor: encomenda.paciente,
                  destaque: true,
                ),
              ),
              _ParDeCampos(
                _Campo(
                  etiqueta: 'Idade',
                  valor: idade == null ? null : '$idade anos',
                ),
                _Campo(etiqueta: 'Sexo', valor: _textoSexo()),
              ),
              // A natureza é da encomenda: vale para todos os trabalhos
              _ParDeCampos(
                _Campo(
                  etiqueta: 'Natureza',
                  valor: textoDaNatureza(encomenda.natureza),
                ),
                _Campo(
                  etiqueta: 'Prazo',
                  valor: prazo == null ? null : dataCompleta(prazo),
                  destaque: true,
                ),
              ),
              _ParDeCampos(
                _Campo(
                  etiqueta: 'Próxima consulta',
                  valor: consulta == null ? null : dataCompleta(consulta),
                ),
              ),
              if (observacoes != null && observacoes.isNotEmpty) ...[
                const Divider(height: 1, color: CoresApp.linha),
                _Campo(etiqueta: 'Observações', valor: observacoes),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            trabalhos.length == 1
                ? '1 trabalho'
                : '${trabalhos.length} trabalhos',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: CoresApp.textoForte,
            ),
          ),
        ),
        for (final (indice, trabalho) in trabalhos.indexed)
          _CartaoTrabalho(numero: indice + 1, trabalho: trabalho),
      ],
    );
  }
}

// Dois campos lado a lado, como na grelha do protótipo.
// Sem o da direita, o da esquerda fica na mesma coluna dos outros.
class _ParDeCampos extends StatelessWidget {
  const _ParDeCampos(this.esquerda, [this.direita]);

  final Widget esquerda;
  final Widget? direita;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Expanded(child: esquerda),
        Expanded(child: direita ?? const SizedBox.shrink()),
      ],
    );
  }
}

// "ETIQUETA" pequena e o valor por baixo. Sem valor mostra "—".
class _Campo extends StatelessWidget {
  const _Campo({required this.etiqueta, this.valor, this.destaque = false});

  final String etiqueta;
  final String? valor;
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    final temValor = valor != null && valor!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 0.6,
            color: CoresApp.textoSuave,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          temValor ? valor! : '—',
          style: TextStyle(
            fontSize: 14,
            height: 1.4,
            fontWeight: destaque ? FontWeight.w700 : FontWeight.w400,
            color: CoresApp.textoForte,
          ),
        ),
      ],
    );
  }
}

// Um trabalho da encomenda: tipo, cor e odontograma.
class _CartaoTrabalho extends StatelessWidget {
  const _CartaoTrabalho({required this.numero, required this.trabalho});

  final int numero;
  final TrabalhoEncomenda trabalho;

  @override
  Widget build(BuildContext context) {
    final cor = trabalho.cor;
    return CartaoSeccao(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'TRABALHO $numero',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: CoresApp.douradoEscuro,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            trabalho.tipoTrabalho,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: CoresApp.textoForte,
            ),
          ),
          if (cor != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: _EtiquetaCor(cor: cor),
            ),
          ],
          const SizedBox(height: 16),
          if (trabalho.dentes.isEmpty)
            const Text(
              'Sem dentes indicados.',
              style: TextStyle(color: CoresApp.textoSuave),
            )
          else
            // Odontograma só de leitura, num fundo cinzento como no protótipo
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CoresApp.fundo,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: CoresApp.linha),
              ),
              child: Odontograma(selecionados: trabalho.dentes),
            ),
        ],
      ),
    );
  }
}

// Cor do trabalho (escala VITA).
class _EtiquetaCor extends StatelessWidget {
  const _EtiquetaCor({required this.cor});

  final String cor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: CoresApp.douradoClaro,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.palette_outlined,
            size: 14,
            color: CoresApp.douradoEscuro,
          ),
          const SizedBox(width: 4),
          Text(
            'Cor $cor',
            style: const TextStyle(fontSize: 12, color: CoresApp.douradoEscuro),
          ),
        ],
      ),
    );
  }
}

// Aviso com o motivo da rejeição ou da espera.
class _CaixaMotivo extends StatelessWidget {
  const _CaixaMotivo({required this.estado, required this.motivo});

  final String estado;
  final String motivo;

  @override
  Widget build(BuildContext context) {
    final rejeitada = estado == 'Rejeitado';
    final cor = rejeitada ? CoresApp.erro : CoresApp.aviso;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: rejeitada ? CoresApp.erroClaro : CoresApp.avisoClaro,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cor.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            rejeitada ? Icons.block : Icons.pause_circle_outline,
            size: 20,
            color: cor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rejeitada ? 'Encomenda rejeitada' : 'Encomenda em espera',
                  style: TextStyle(fontWeight: FontWeight.w600, color: cor),
                ),
                const SizedBox(height: 4),
                Text(
                  motivo,
                  style: const TextStyle(height: 1.4, color: CoresApp.texto),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
