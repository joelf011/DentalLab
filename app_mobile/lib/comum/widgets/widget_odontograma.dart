import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:app_mobile/comum/tema/cores_app.dart';

import 'formas_odontograma.g.dart';

// Mantém os mesmos parâmetros para o modo de leitura dos detalhes.
class Odontograma extends StatefulWidget {
  const Odontograma({super.key, required this.selecionados, this.aoMudar});

  final List<int> selecionados;
  final ValueChanged<List<int>>? aoMudar;

  static const superiorDireito = [18, 17, 16, 15, 14, 13, 12, 11];
  static const superiorEsquerdo = [21, 22, 23, 24, 25, 26, 27, 28];
  static const inferiorDireito = [48, 47, 46, 45, 44, 43, 42, 41];
  static const inferiorEsquerdo = [31, 32, 33, 34, 35, 36, 37, 38];

  @override
  State<Odontograma> createState() => _OdontogramaState();
}

class _OdontogramaState extends State<Odontograma> {
  void _selecionarTodos() {
    widget.aoMudar?.call([
      ...Odontograma.superiorDireito,
      ...Odontograma.superiorEsquerdo,
      ...Odontograma.inferiorDireito,
      ...Odontograma.inferiorEsquerdo,
    ]);
  }

  void _limpar() => widget.aoMudar?.call([]);

  Widget _quadrante(String legenda, List<int> dentes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          legenda,
          style: const TextStyle(fontSize: 11, color: CoresApp.textoSuave),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final dente in dentes)
              Expanded(
                child: _Dente(
                  numero: dente,
                  selecionados: widget.selecionados,
                  aoMudar: widget.aoMudar,
                ),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ordenados = widget.selecionados.toSet().toList()..sort();
    const estiloAcao = ButtonStyle(
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
      textStyle: WidgetStatePropertyAll(
        TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (widget.aoMudar != null)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              OutlinedButton(
                style: estiloAcao,
                onPressed: _selecionarTodos,
                child: const Text('Selecionar todos'),
              ),
              TextButton(
                style: estiloAcao.merge(
                  TextButton.styleFrom(foregroundColor: CoresApp.douradoEscuro),
                ),
                onPressed: ordenados.isEmpty ? null : _limpar,
                child: const Text('Limpar seleção'),
              ),
            ],
          ),
        _quadrante('Superior direito', Odontograma.superiorDireito),
        _quadrante('Superior esquerdo', Odontograma.superiorEsquerdo),
        const Divider(),
        _quadrante('Inferior direito', Odontograma.inferiorDireito),
        _quadrante('Inferior esquerdo', Odontograma.inferiorEsquerdo),
        Text(
          'Selecionados: ${ordenados.isEmpty ? 'nenhum' : ordenados.join(', ')}',
          style: const TextStyle(fontSize: 12, color: CoresApp.douradoEscuro),
        ),
      ],
    );
  }
}

class _Dente extends StatefulWidget {
  const _Dente({
    required this.numero,
    required this.selecionados,
    required this.aoMudar,
  });

  final int numero;
  final List<int> selecionados;
  final ValueChanged<List<int>>? aoMudar;

  @override
  State<_Dente> createState() => _DenteState();
}

class _DenteState extends State<_Dente> {
  void _tocar() {
    final novaLista = widget.selecionados.contains(widget.numero)
        ? widget.selecionados.where((dente) => dente != widget.numero).toList()
        : [...widget.selecionados, widget.numero];
    widget.aoMudar?.call(novaLista);
  }

  @override
  Widget build(BuildContext context) {
    final selecionado = widget.selecionados.contains(widget.numero);
    final inferior = widget.numero >= 30;
    final numero = Text(
      '${widget.numero}',
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: selecionado ? CoresApp.douradoEscuro : CoresApp.textoSuave,
      ),
    );
    return Semantics(
      label: 'Dente ${widget.numero}',
      selected: selecionado,
      button: widget.aoMudar != null,
      child: Tooltip(
        message: 'Dente ${widget.numero}',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(6),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.aoMudar == null ? null : _tocar,
              hoverColor: CoresApp.douradoClaro,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  children: [
                    if (!inferior) numero,
                    SizedBox(
                      height: 56,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _DesenhoDente(
                          formasOdontograma[widget.numero]!,
                          selecionado,
                        ),
                      ),
                    ),
                    if (inferior) numero,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesenhoDente extends CustomPainter {
  const _DesenhoDente(this.forma, this.selecionado);

  final FormaDente forma;
  final bool selecionado;

  @override
  void paint(Canvas canvas, Size size) {
    final escala = math.min(
      size.width / tamanhoDesenhoDente.width,
      size.height / tamanhoDesenhoDente.height,
    );
    canvas.save();
    canvas.translate(
      (size.width - tamanhoDesenhoDente.width * escala) / 2,
      (size.height - tamanhoDesenhoDente.height * escala) / 2,
    );
    canvas.scale(escala);

    final pincel = Paint();
    final borda = Paint()
      ..color = selecionado ? corContornoDenteSelecionado : corContornoDente
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.02
      ..strokeJoin = StrokeJoin.round;
    final detalhe = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final corDetalhe = selecionado
        ? corDetalheDenteSelecionado
        : corDetalheDente;

    pincel.color = selecionado ? corRaizDenteSelecionado : corRaizDente;
    canvas.drawPath(forma.contorno, pincel);
    canvas.drawPath(forma.contorno, borda);
    canvas.save();
    canvas.clipPath(forma.contorno);
    detalhe
      ..color = corDetalhe.withValues(alpha: 0.53)
      ..strokeWidth = 0.85;
    canvas.drawPath(forma.detalheRaiz, detalhe);
    canvas.restore();

    pincel.color = selecionado ? corCoroaDenteSelecionado : corCoroaDente;
    canvas.drawPath(forma.coroa, pincel);
    canvas.drawPath(forma.coroa, borda);
    canvas.save();
    canvas.clipPath(forma.coroa);
    detalhe
      ..color = corDetalhe.withValues(alpha: 0.65)
      ..strokeWidth = 0.9;
    canvas.drawPath(forma.detalheCoroa, detalhe);
    canvas.restore();

    if (selecionado) {
      pincel.color = CoresApp.superficie;
      canvas.drawCircle(forma.marca, 7, pincel);
      canvas.translate(forma.marca.dx, forma.marca.dy);
      final visto = Path()
        ..moveTo(-3.5, 0)
        ..lineTo(-1, 2.5)
        ..lineTo(3.7, -2.8);
      detalhe
        ..color = corMarcaDenteSelecionado
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.8;
      canvas.drawPath(visto, detalhe);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_DesenhoDente oldDelegate) =>
      oldDelegate.forma != forma || oldDelegate.selecionado != selecionado;
}
