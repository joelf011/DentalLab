import 'package:app_mobile/cliente/dados/encomenda_nova.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import 'package:app_mobile/comum/tema/cores_app.dart';

class ZonaFicheiros extends StatefulWidget {
  const ZonaFicheiros({
    super.key,
    required this.fotografias,
    required this.ficheiros,
    required this.aoMudar,
    this.aoSairDaApp,
    this.aoVoltarAApp,
  });

  final bool fotografias;
  final Map<String, Anexo> ficheiros;
  final ValueChanged<Map<String, Anexo>> aoMudar;
  // A câmara, a galeria e os ficheiros do telemóvel abrem por cima da app,
  // que fica em segundo plano (ver RascunhoEncomenda).
  // aoSairDaApp: chamado (e esperado) antes de abrirem;
  // aoVoltarAApp: chamado quando fecham.
  final Future<void> Function()? aoSairDaApp;
  final VoidCallback? aoVoltarAApp;

  @override
  State<ZonaFicheiros> createState() => _ZonaFicheirosState();
}

class _ZonaFicheirosState extends State<ZonaFicheiros> {
  final _seletor = ImagePicker();
  bool _aEscolher = false;

  String? _erro;

  // A câmara existe em Android, iOS e na web; no Windows não há.
  bool get _temCamara =>
      widget.fotografias && _seletor.supportsImageSource(ImageSource.camera);

  // Tirar uma fotografia na hora. Fica junto das outras fotografias do
  // trabalho e é enviada com a encomenda, tal como as da galeria.
  // O image_picker pede a autorização da câmara ao sistema quando é preciso.
  Future<void> _tirarFotografia() async {
    setState(() {
      _aEscolher = true;
      _erro = null;
    });
    try {
      await widget.aoSairDaApp?.call();
      final foto = await _seletor.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (foto == null || !mounted) return; // cancelou
      // Nome único: a data/hora em milissegundos
      final nome = 'foto_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final bytes = await foto.readAsBytes();
      final erro = validarAnexo(nome, bytes.length);
      if (erro != null) {
        _erro = erro;
        return;
      }
      if (!mounted) return;
      widget.aoMudar({...widget.ficheiros, foto.path: Anexo(nome, bytes)});
    } on PlatformException catch (erro) {
      _erro = erro.code == 'camera_access_denied'
          ? 'Sem autorização para usar a câmara. Pode dá-la nas definições do telemóvel.'
          : 'Não foi possível abrir a câmara. Tente novamente.';
    } catch (_) {
      _erro = 'Não foi possível abrir a câmara. Tente novamente.';
    } finally {
      widget.aoVoltarAApp?.call();
      if (mounted) setState(() => _aEscolher = false);
    }
  }

  // Tira uma fotografia da lista do trabalho (o "×" da miniatura).
  void _remover(String chave) {
    widget.aoMudar({...widget.ficheiros}..remove(chave));
  }

  Future<void> _escolher() async {
    setState(() {
      _aEscolher = true;
      _erro = null;
    });
    try {
      await widget.aoSairDaApp?.call();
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
      widget.aoVoltarAApp?.call();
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
                if (_temCamara)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _aEscolher ? null : _tirarFotografia,
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: const Text('Câmara'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _aEscolher ? null : _escolher,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Galeria'),
                      ),
                    ],
                  ),
                if (_erro != null)
                  Text(_erro!, style: const TextStyle(color: CoresApp.erro)),
                // Fotografias: em miniatura, para ver qual foi adicionada.
                // Os outros ficheiros: o nome.
                if (widget.fotografias && widget.ficheiros.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final MapEntry(key: chave, value: anexo)
                          in widget.ficheiros.entries)
                        _Miniatura(
                          anexo: anexo,
                          aoRemover: () => _remover(chave),
                        ),
                    ],
                  )
                else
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

// Uma fotografia em pequeno, com um "×" para a remover.
class _Miniatura extends StatelessWidget {
  const _Miniatura({required this.anexo, required this.aoRemover});

  final Anexo anexo;
  final VoidCallback aoRemover;

  static const _lado = 72.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _lado,
      height: _lado,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: ColoredBox(
              color: CoresApp.fundo,
              child: Image.memory(
                anexo.bytes,
                fit: BoxFit.cover,
                // Lê a imagem já reduzida: poupa memória com fotos grandes
                cacheWidth: (_lado * 3).round(),
                semanticLabel: anexo.nome,
                errorBuilder: (context, erro, pilha) => Tooltip(
                  message: anexo.nome,
                  child: const Icon(
                    Icons.broken_image_outlined,
                    color: CoresApp.textoSuave,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: IconButton(
              onPressed: aoRemover,
              tooltip: 'Remover fotografia',
              icon: const Icon(Icons.close),
              iconSize: 16,
              style: IconButton.styleFrom(
                backgroundColor: Colors.black54,
                foregroundColor: Colors.white,
                minimumSize: const Size(28, 28),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
