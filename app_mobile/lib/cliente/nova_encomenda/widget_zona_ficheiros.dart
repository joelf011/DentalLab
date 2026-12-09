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
  });

  final bool fotografias;
  // Caminho (ou URI na web) e nome apresentado ao utilizador.
  final Map<String, String> ficheiros;
  final ValueChanged<Map<String, String>> aoMudar;

  @override
  State<ZonaFicheiros> createState() => _ZonaFicheirosState();
}

class _ZonaFicheirosState extends State<ZonaFicheiros> {
  final _seletor = ImagePicker();
  bool _aEscolher = false;
  // As imagens das miniaturas, lidas uma só vez por caminho
  final Map<String, Future<Uint8List>> _imagens = {};

  // XFile lê o caminho do telemóvel e também o endereço "blob:" da web.
  Future<Uint8List> _imagemDe(String caminho) =>
      _imagens.putIfAbsent(caminho, () => XFile(caminho).readAsBytes());

  // Tira uma fotografia da lista do trabalho (o "×" da miniatura).
  void _remover(String caminho) {
    _imagens.remove(caminho);
    widget.aoMudar({...widget.ficheiros}..remove(caminho));
  }

  // A câmara existe em Android, iOS e na web; no Windows não há.
  bool get _temCamara =>
      widget.fotografias && _seletor.supportsImageSource(ImageSource.camera);

  void _mostrarAviso(String mensagem) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(mensagem)));
  }

  // Tirar uma fotografia na hora. Fica junto das outras fotografias do
  // trabalho e é enviada com a encomenda, tal como as da galeria.
  // O image_picker pede a autorização da câmara ao sistema quando é preciso.
  Future<void> _tirarFotografia() async {
    setState(() => _aEscolher = true);
    try {
      final foto = await _seletor.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (foto == null || !mounted) return; // cancelou
      // Nome único: a data/hora em milissegundos
      final nome = 'foto_${DateTime.now().millisecondsSinceEpoch}.jpg';
      widget.aoMudar({...widget.ficheiros, foto.path: nome});
    } on PlatformException catch (erro) {
      if (!mounted) return;
      _mostrarAviso(
        erro.code == 'camera_access_denied'
            ? 'Sem autorização para usar a câmara. Pode dá-la nas definições do telemóvel.'
            : 'Não foi possível abrir a câmara. Tente novamente.',
      );
    } catch (_) {
      if (!mounted) return;
      _mostrarAviso('Não foi possível abrir a câmara. Tente novamente.');
    } finally {
      if (mounted) setState(() => _aEscolher = false);
    }
  }

  Future<void> _escolher() async {
    setState(() => _aEscolher = true);
    try {
      final novos = <String, String>{};
      if (widget.fotografias) {
        final imagens = await ImagePicker().pickMultiImage();
        for (final imagem in imagens) {
          novos[imagem.path] = imagem.name;
        }
      } else {
        final ficheiros = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['stl', 'zip'],
        );
        for (final ficheiro in ficheiros) {
          final extensao = ficheiro.extension?.toLowerCase();
          if (extensao == 'stl' || extensao == 'zip') {
            novos[ficheiro.path ?? ficheiro.uri.toString()] = ficheiro.name;
          }
        }
      }
      if (!mounted || novos.isEmpty) return;
      widget.aoMudar({...widget.ficheiros, ...novos});
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível abrir o seletor. Tente novamente.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _aEscolher = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titulo = widget.fotografias ? 'Fotografias' : 'Ficheiros STL ou ZIP';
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
                      : 'Selecione os ficheiros digitais',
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
                // Fotografias: em miniatura, para ver qual foi adicionada.
                // Ficheiros STL ou ZIP: o nome.
                if (widget.fotografias && widget.ficheiros.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final MapEntry(key: caminho, value: nome)
                          in widget.ficheiros.entries)
                        _Miniatura(
                          imagem: _imagemDe(caminho),
                          nome: nome,
                          aoRemover: () => _remover(caminho),
                        ),
                    ],
                  )
                else
                  for (final nome in widget.ficheiros.values)
                    Text(
                      nome,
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

// Uma fotografia em pequeno, com um "×" para a remover
// (enquanto a imagem não abre, fica só o fundo).
class _Miniatura extends StatelessWidget {
  const _Miniatura({
    required this.imagem,
    required this.nome,
    required this.aoRemover,
  });

  final Future<Uint8List> imagem;
  final String nome;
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
              child: FutureBuilder<Uint8List>(
                future: imagem,
                builder: (context, estado) {
                  final bytes = estado.data;
                  if (estado.hasError) return _semImagem();
                  if (bytes == null) return const SizedBox.shrink();
                  return Image.memory(
                    bytes,
                    fit: BoxFit.cover,
                    // Lê a imagem já reduzida: poupa memória com fotos grandes
                    cacheWidth: (_lado * 3).round(),
                    semanticLabel: nome,
                    errorBuilder: (context, erro, pilha) => _semImagem(),
                  );
                },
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

  Widget _semImagem() {
    return Tooltip(
      message: nome,
      child: const Icon(
        Icons.broken_image_outlined,
        color: CoresApp.textoSuave,
      ),
    );
  }
}
