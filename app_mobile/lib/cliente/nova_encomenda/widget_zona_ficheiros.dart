import 'package:app_mobile/cliente/dados/encomenda_nova.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import 'package:app_mobile/comum/tema/cores_app.dart';

class ZonaFicheiros extends StatefulWidget {
  const ZonaFicheiros({
    super.key,
    required this.fotografias,
    required this.ficheiros,
    required this.aoMudar,
  });

  final bool fotografias;
  final Map<String, Anexo> ficheiros;
  final ValueChanged<Map<String, Anexo>> aoMudar;

  @override
  State<ZonaFicheiros> createState() => _ZonaFicheirosState();
}

class _ZonaFicheirosState extends State<ZonaFicheiros> {
  bool _aEscolher = false;

  String? _erro;

  Future<void> _escolher() async {
    setState(() {
      _aEscolher = true;
      _erro = null;
    });
    try {
      final novos = <String, Anexo>{};
      final erros = <String>[];
      if (widget.fotografias) {
        for (final imagem in await ImagePicker().pickMultiImage()) {
          final erro = validarAnexo(imagem.name, await imagem.length());
          if (erro != null) {
            erros.add(erro);
            continue;
          }
          novos[imagem.path] = Anexo(imagem.name, await imagem.readAsBytes());
        }
      } else {
        final ficheiros = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: extensoesAnexo,
        );
        for (final f in ficheiros) {
          final erro = validarAnexo(f.name, await f.length() ?? 0);
          if (erro != null) {
            erros.add(erro);
            continue;
          }
          final bytes = await f.readAsBytes();
          if (bytes.length > limiteAnexo) {
            erros.add('${f.name} excede 50 MB.');
            continue;
          }
          novos[f.uri.toString()] = Anexo(f.name, bytes);
        }
      }
      if (!mounted) return;
      if (novos.isNotEmpty) widget.aoMudar({...widget.ficheiros, ...novos});
      if (erros.isNotEmpty) _erro = erros.join('\n');
    } catch (_) {
      _erro = 'Não foi possível ler os ficheiros. Tente novamente.';
    } finally {
      if (mounted) setState(() => _aEscolher = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titulo = widget.fotografias ? 'Fotografias' : 'Ficheiros';
    return Material(
      color: widget.fotografias ? CoresApp.superficie : CoresApp.douradoClaro,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: CoresApp.linha),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _aEscolher ? null : _escolher,
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              spacing: 8,
              children: [
                if (_aEscolher)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(
                    widget.fotografias
                        ? Icons.add_a_photo_outlined
                        : Icons.upload_file,
                    color: CoresApp.douradoEscuro,
                  ),
                Text(
                  titulo,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  widget.fotografias
                      ? 'Adicione fotografias clínicas ou de apoio'
                      : 'STL, ZIP, PLY, OBJ, JPG, JPEG, PNG, HEIC, WEBP ou PDF · até 50 MB',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: CoresApp.textoSuave,
                  ),
                ),
                if (_erro != null)
                  Text(_erro!, style: const TextStyle(color: CoresApp.erro)),
                for (final nome in widget.ficheiros.values)
                  Text(
                    nome.nome,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
