import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:app_mobile/comum/anexos.dart';
import 'package:app_mobile/comum/api.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';

// O texto de uma nota, com os anexos por baixo.
// As fotografias abrem-se num preview (com zoom); os outros ficheiros
// (STL, PDF...) só se indicam, porque se descarregam no site.
// ficheiros: os ficheiros da encomenda ou do trabalho, para encontrar cada anexo pelo nome.
class TextoNota extends StatelessWidget {
  const TextoNota({super.key, required this.texto, required this.ficheiros});

  final String texto;
  final List<FicheiroAnexo> ficheiros;

  @override
  Widget build(BuildContext context) {
    final nota = partirNota(texto);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (nota.corpo.isNotEmpty)
          Text(
            nota.corpo,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: CoresApp.textoForte,
            ),
          ),
        for (final nome in nota.anexos)
          _Anexo(nome: nome, ficheiros: ficheiros),
      ],
    );
  }
}

class _Anexo extends StatelessWidget {
  const _Anexo({required this.nome, required this.ficheiros});

  final String nome;
  final List<FicheiroAnexo> ficheiros;

  @override
  Widget build(BuildContext context) {
    final ficheiro = ficheiroComNome(ficheiros, nome);
    final foto = ficheiro != null && eFotografia(nome);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: InkWell(
        onTap: foto ? () => mostrarFotografia(context, ficheiro) : null,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Icon(
                foto ? Icons.image_outlined : Icons.attach_file,
                size: 18,
                color: foto ? CoresApp.douradoEscuro : CoresApp.textoSuave,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  foto ? nome : '$nome · abre-se no site',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: foto ? FontWeight.w600 : FontWeight.normal,
                    color: foto ? CoresApp.douradoEscuro : CoresApp.textoSuave,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Abre uma fotografia em ecrã inteiro (descarrega-a com GET /ficheiros/:id).
Future<void> mostrarFotografia(BuildContext context, FicheiroAnexo ficheiro) {
  return showDialog<void>(
    context: context,
    builder: (context) => _JanelaFotografia(ficheiro: ficheiro),
  );
}

class _JanelaFotografia extends StatefulWidget {
  const _JanelaFotografia({required this.ficheiro});

  final FicheiroAnexo ficheiro;

  @override
  State<_JanelaFotografia> createState() => _JanelaFotografiaState();
}

class _JanelaFotografiaState extends State<_JanelaFotografia> {
  late final Future<Uint8List> _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = descarregarBytes('/ficheiros/${widget.ficheiro.id}');
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: FutureBuilder<Uint8List>(
              future: _bytes,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        snapshot.error.toString().replaceFirst(
                          'Exception: ',
                          '',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  );
                }
                // InteractiveViewer: aproximar com dois dedos
                return InteractiveViewer(
                  maxScale: 5,
                  child: Center(child: Image.memory(snapshot.data!)),
                );
              },
            ),
          ),
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: SafeArea(
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Fechar',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                  Expanded(
                    child: Text(
                      widget.ficheiro.nome,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
