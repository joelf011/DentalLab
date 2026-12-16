import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/colaborador/dados/fotos_pendentes.dart';
import 'package:app_mobile/colaborador/dados/rascunho_fotografia.dart';
import 'package:app_mobile/colaborador/dados/registo_etapa.dart';
import 'package:app_mobile/colaborador/dados/servidor_colaborador.dart';
import 'package:app_mobile/colaborador/dados/trabalho.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/widget_cabecalho_janela.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/validacoes.dart';
import 'package:app_mobile/comum/widgets/widget_campo_texto.dart';

// Janela "Adicionar Nota": nota interna do trabalho (a clínica não a vê), com
// uma fotografia opcional, tirada com a câmara ou escolhida da galeria
// (package image_picker).
// A nota é sempre obrigatória: uma fotografia nunca vai sem uma nota a dizer o
// que mostra. Com fotografia, primeiro vai a fotografia e depois a nota, com a
// fotografia anexada e ligada à etapa atual (notaDaFotografia); passa para a
// etapa seguinte. Sem fotografia, vai só a nota.
//
// Abre-se com: mostrarJanelaNota(context, trabalho)
// emOsMeus: aberta num cartão de "Os Meus" (senão, no detalhe do trabalho).
// fotografia e descricao: o que havia antes de o Android fechar a app
// (RascunhoFotografia).
Future<void> mostrarJanelaNota(
  BuildContext context,
  Trabalho trabalho, {
  bool emOsMeus = false,
  XFile? fotografia,
  String descricao = '',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => JanelaNota(
      trabalho: trabalho,
      emOsMeus: emOsMeus,
      fotografia: fotografia,
      descricao: descricao,
    ),
  );
}

// Nome único da fotografia: a data/hora em milissegundos, com a extensão da
// imagem (a câmara dá .jpg; da galeria também pode vir .png, .heic ou .webp).
String nomeDaFotografia(String nomeOriginal, DateTime momento) {
  final ponto = nomeOriginal.lastIndexOf('.');
  final extensao = ponto == -1
      ? '.jpg'
      : nomeOriginal.substring(ponto).toLowerCase();
  return 'foto_${momento.millisecondsSinceEpoch}$extensao';
}

class JanelaNota extends StatefulWidget {
  const JanelaNota({
    super.key,
    required this.trabalho,
    this.emOsMeus = false,
    this.fotografia,
    this.descricao = '',
  });

  final Trabalho trabalho;
  final bool emOsMeus;
  final XFile? fotografia;
  final String descricao;

  @override
  State<JanelaNota> createState() => _JanelaNotaState();
}

class _JanelaNotaState extends State<JanelaNota> {
  final _servidor = const ServidorColaborador();
  final _seletor = ImagePicker();
  final _formulario = GlobalKey<FormState>();
  late TextEditingController _controladorNota;
  XFile? _fotografia;
  Uint8List? _bytes; // a imagem em memória, para a mostrar (também na web)
  String? _nome; // o nome com que vai para a API (o mesmo, se repetir)
  int? _ficheiroId; // envio direto: a fotografia já foi, falta a nota
  bool _aGuardar = false;
  String? _erro; // a mensagem da API, se não for possível guardar
  // Fotografias deste trabalho guardadas no telemóvel, ainda por enviar
  Future<int>? _porEnviar;

  @override
  void initState() {
    super.initState();
    _controladorNota = TextEditingController(text: widget.descricao);
    if (widget.fotografia != null) _mostrar(widget.fotografia!);
    if (FotosPendentes.disponivel) {
      _porEnviar = FotosPendentes.obter(
        trabalhoId: widget.trabalho.id,
      ).then((fotos) => fotos.length);
    }
  }

  @override
  void dispose() {
    _controladorNota.dispose();
    super.dispose();
  }

  void _fechar() {
    Navigator.pop(context);
  }

  // Com fotografia, a mensagem diz porquê: sem nota, ninguém sabe o que mostra
  // a fotografia nem porque foi tirada.
  String? _validarNota(String? valor) {
    final vazia = valor == null || valor.trim().isEmpty;
    if (vazia && _fotografia != null) {
      return 'Escreva uma nota a descrever a fotografia.';
    }
    return validarObrigatorio(valor);
  }

  // Enquanto a câmara ou a galeria estão abertas, fica guardado no telemóvel
  // onde estava esta janela, para a reabrir se o Android fechar a app.
  Future<void> _escolher(ImageSource origem) async {
    final sessao = Sessao.atual;
    if (sessao != null) {
      await RascunhoFotografia(
        utilizadorId: sessao.id,
        trabalhoId: widget.trabalho.id,
        emOsMeus: widget.emOsMeus,
        descricao: _controladorNota.text,
      ).guardar();
    }
    final XFile? fotografia;
    try {
      // maxWidth e imageQuality: a fotografia fica mais leve para enviar
      fotografia = await _seletor.pickImage(
        source: origem,
        maxWidth: 1600,
        imageQuality: 85,
      );
    } on Exception {
      _avisarErro();
      return;
    } finally {
      await RascunhoFotografia.apagar();
    }
    if (fotografia != null) await _mostrar(fotografia);
  }

  Future<void> _mostrar(XFile fotografia) async {
    try {
      final bytes = await fotografia.readAsBytes();
      if (!mounted) return;
      setState(() {
        _fotografia = fotografia;
        _bytes = bytes;
        _nome = null;
        _ficheiroId = null;
        _erro = null;
      });
    } on Exception {
      _avisarErro();
    }
  }

  void _avisarErro() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Não foi possível abrir a fotografia.')),
    );
  }

  void _usarCamara() {
    _escolher(ImageSource.camera);
  }

  void _usarGaleria() {
    _escolher(ImageSource.gallery);
  }

  // Fica só a nota.
  void _removerFotografia() {
    setState(() {
      _fotografia = null;
      _bytes = null;
      _nome = null;
      _erro = null;
    });
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() {
      _aGuardar = true;
      _erro = null;
    });
    final texto = _controladorNota.text.trim();
    final fotografia = _fotografia;
    final bytes = _bytes;
    var enviada = true;
    try {
      if (fotografia == null || bytes == null) {
        await _servidor.adicionarNota(widget.trabalho.id, texto);
      } else {
        enviada = await _enviarComFotografia(texto, fotografia, bytes);
      }
    } on Exception catch (erro) {
      // Ex.: sem ligação: a nota continua escrita para tentar outra vez
      if (!mounted) return;
      setState(() {
        _aGuardar = false;
        _erro = erro.toString().replaceFirst('Exception: ', '');
      });
      return;
    }
    if (!mounted) return;
    final mensageiro = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    mensageiro.showSnackBar(
      SnackBar(
        content: Text(
          enviada
              ? 'Nota adicionada'
              : 'Não foi possível enviar agora. A nota e a fotografia ficaram '
                    'guardadas no telemóvel e são enviadas mais tarde.',
        ),
      ),
    );
  }

  // Devolve false se ficou guardada no telemóvel para enviar mais tarde.
  Future<bool> _enviarComFotografia(
    String texto,
    XFile fotografia,
    Uint8List bytes,
  ) async {
    final nome = _nome ??= nomeDaFotografia(fotografia.name, DateTime.now());
    final nota = notaDaFotografia(texto, nome);
    final etapaId = widget.trabalho.etapaAtual?.id;
    if (FotosPendentes.disponivel) {
      // Primeiro fica guardada no telemóvel (fila), depois vai para a API:
      // se não houver rede, não se perde e é enviada mais tarde.
      final id = await FotosPendentes.guardar(
        trabalhoId: widget.trabalho.id,
        nome: nome,
        bytes: bytes,
        nota: nota,
        etapaTrabalhoId: etapaId,
      );
      await FotosPendentes.enviar();
      return !await FotosPendentes.existe(id);
    }
    // Primeiro a fotografia, depois a nota com a fotografia anexada.
    final ficheiroId = _ficheiroId ??= await _servidor.adicionarFotografia(
      widget.trabalho.id,
      nome,
      bytes,
    );
    await _servidor.adicionarNota(
      widget.trabalho.id,
      nota,
      ficheiros: [ficheiroId],
      etapaTrabalhoId: etapaId,
    );
    return true;
  }

  Widget _fotografiaOpcional() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CoresApp.fundo,
        border: Border.all(color: CoresApp.linha, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const EtiquetaCampo('Fotografia (opcional)'),
          const SizedBox(height: 12),
          if (_bytes != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(_bytes!, height: 180, fit: BoxFit.cover),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                // Se a fotografia já foi para a API e só falta a nota, já
                // não se tira: ficava uma fotografia sem nota.
                onPressed: _aGuardar || _ficheiroId != null
                    ? null
                    : _removerFotografia,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Remover fotografia'),
              ),
            ),
          ] else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _aGuardar ? null : _usarCamara,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Câmara'),
                ),
                OutlinedButton.icon(
                  onPressed: _aGuardar ? null : _usarGaleria,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Galeria'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  // "2 fotografias deste trabalho à espera de envio" (nada, se não houver)
  Widget _avisoPorEnviar() {
    return FutureBuilder<int>(
      future: _porEnviar,
      builder: (context, estado) {
        final total = estado.data ?? 0;
        if (total == 0) return const SizedBox.shrink();
        final texto = total == 1
            ? '1 fotografia deste trabalho à espera de envio'
            : '$total fotografias deste trabalho à espera de envio';
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              const Icon(Icons.schedule, size: 16, color: CoresApp.aviso),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  texto,
                  style: const TextStyle(fontSize: 12, color: CoresApp.aviso),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formulario,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                CabecalhoJanela(titulo: 'Adicionar Nota', aoFechar: _fechar),
                CampoTexto(
                  etiqueta: 'Nota interna',
                  controlador: _controladorNota,
                  dica: 'Escreva a nota...',
                  linhas: 4,
                  validador: _validarNota,
                ),
                const SizedBox(height: 16),
                _fotografiaOpcional(),
                _avisoPorEnviar(),
                if (_erro != null) ...[
                  const SizedBox(height: 16),
                  Text(_erro!, style: const TextStyle(color: CoresApp.erro)),
                ],
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _aGuardar ? null : _fechar,
                        child: const Text('Cancelar'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _aGuardar ? null : _guardar,
                        child: const Text('Guardar'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
