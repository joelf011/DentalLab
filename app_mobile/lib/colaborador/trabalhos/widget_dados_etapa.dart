import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/colaborador/dados/fotos_pendentes.dart';
import 'package:app_mobile/colaborador/dados/registo_etapa.dart';
import 'package:app_mobile/colaborador/dados/servidor_colaborador.dart';
import 'package:app_mobile/colaborador/dados/trabalho.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/janela_fotografia.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/janela_nota.dart';
import 'package:app_mobile/comum/ficheiro.dart';
import 'package:app_mobile/comum/formatar_datas.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_etiqueta_natureza.dart';

// "Ver dados do trabalho" nos cartões de "Os Meus": a etapa atual, a anterior
// e a seguinte, a cor e os dentes, as notas e fotografias deixadas na etapa
// anterior e as que já foram registadas nesta.
// Com a etapa iniciada (emExecucao) dá também para escrever uma nota interna
// ou tirar uma fotografia sem abrir o trabalho: aparecem logo em "Nesta etapa".
// As notas e as fotografias só são pedidas à API quando se abre esta secção.
class DadosDaEtapa extends StatefulWidget {
  const DadosDaEtapa({
    super.key,
    required this.trabalho,
    required this.emExecucao,
    required this.aoAbrir,
  });

  final Trabalho trabalho;
  final bool emExecucao;
  final VoidCallback aoAbrir;

  @override
  State<DadosDaEtapa> createState() => _DadosDaEtapaState();
}

// O que ficou registado na etapa anterior e o que já foi registado nesta.
class _Registos {
  const _Registos({this.daAnterior = const [], this.nestaEtapa = const []});

  final List<RegistoEtapa> daAnterior;
  final List<RegistoEtapa> nestaEtapa;
}

class _DadosDaEtapaState extends State<DadosDaEtapa> {
  final _servidor = const ServidorColaborador();
  late Future<_Registos> _futuroRegistos;

  @override
  void initState() {
    super.initState();
    _futuroRegistos = _carregar();
  }

  @override
  void didUpdateWidget(DadosDaEtapa antigo) {
    super.didUpdateWidget(antigo);
    // A lista de "Os Meus" foi atualizada: volta a pedir as notas.
    if (antigo.trabalho != widget.trabalho) _futuroRegistos = _carregar();
  }

  Future<_Registos> _carregar() async {
    final trabalho = widget.trabalho;
    final anterior = etapaAnterior(trabalho);
    final atual = trabalho.etapaAtual;
    final desde = anterior?.dataInicio;
    final inicio = atual?.dataInicio;
    if (desde == null && inicio == null) return const _Registos();

    final notas = await _servidor.obterNotas(trabalho.id);
    final ficheiros = await _servidor.obterFotografias(trabalho.id);

    // As fotografias deste trabalho ainda no telemóvel, por enviar.
    final bytes = <String, Uint8List>{};
    var locais = <RegistoEtapa>[];
    if (FotosPendentes.disponivel) {
      try {
        final fotos = await FotosPendentes.obter(trabalhoId: trabalho.id);
        for (final foto in fotos) {
          bytes[foto.nome] = await const Ficheiro().ler(foto.caminhoLocal);
        }
        locais = registosPorEnviar(
          fotos,
          bytes,
          autor: Sessao.atual?.nome ?? '',
        );
      } catch (_) {
        // Sem acesso à fila no telemóvel: mostra só o que está na API.
      }
    }

    List<RegistoEtapa> entre(DateTime desde, DateTime? ate, int etapaId) {
      return registosEntre(
        desde,
        ate,
        etapaId: etapaId,
        notas: notas,
        ficheiros: ficheiros,
        bytes: bytes,
        locais: locais,
      );
    }

    return _Registos(
      daAnterior: desde == null ? const [] : entre(desde, inicio, anterior!.id),
      nestaEtapa: inicio == null ? const [] : entre(inicio, null, atual!.id),
    );
  }

  void _recarregar() {
    if (!mounted) return;
    setState(() {
      _futuroRegistos = _carregar();
    });
  }

  Future<void> _escreverNota() async {
    await mostrarJanelaNota(context, widget.trabalho);
    _recarregar();
  }

  Future<void> _tirarFotografia() async {
    await mostrarJanelaFotografia(context, widget.trabalho, emOsMeus: true);
    _recarregar();
  }

  @override
  Widget build(BuildContext context) {
    final trabalho = widget.trabalho;
    final atual = trabalho.etapaAtual;
    final anterior = etapaAnterior(trabalho);
    final seguinte = etapaSeguinte(trabalho);
    final inicio = atual?.dataInicio;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Linha(
          rotulo: 'Etapa atual',
          valor: atual?.nome ?? 'Sem etapas por fazer',
          detalhe: inicio == null
              ? 'Por iniciar'
              : 'Iniciada em ${dataHora(inicio)}',
        ),
        _Linha(
          rotulo: 'Etapa anterior',
          valor: anterior == null
              ? 'É a primeira etapa'
              : '${anterior.nome} · ${_primeiroNome(anterior.responsavel)}',
        ),
        _Linha(
          rotulo: 'Etapa seguinte',
          valor: seguinte?.nome ?? 'É a última etapa',
        ),
        if (trabalho.cor != null) _Linha(rotulo: 'Cor', valor: trabalho.cor!),
        if (trabalho.dentes.isNotEmpty)
          _Linha(rotulo: 'Dentes', valor: trabalho.dentes.join(', ')),
        Align(
          alignment: Alignment.centerLeft,
          child: EtiquetaNatureza(natureza: trabalho.natureza),
        ),
        FutureBuilder<_Registos>(
          future: _futuroRegistos,
          builder: (context, estado) {
            Widget lista(List<RegistoEtapa> registos, String vazio) {
              if (registos.isEmpty) {
                return Text(
                  vazio,
                  style: const TextStyle(
                    fontSize: 13,
                    color: CoresApp.textoSuave,
                  ),
                );
              }
              return Column(
                spacing: 8,
                children: [
                  for (final registo in registos)
                    _CaixaRegisto(registo: registo),
                ],
              );
            }

            final registos = estado.data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Titulo('NOTAS DA ETAPA ANTERIOR'),
                if (registos != null)
                  lista(registos.daAnterior, 'Sem notas da etapa anterior.')
                else if (estado.hasError)
                  const Text(
                    'Não foi possível carregar as notas.',
                    style: TextStyle(fontSize: 13, color: CoresApp.erro),
                  )
                else
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                if (inicio != null && registos != null) ...[
                  const _Titulo('NESTA ETAPA'),
                  lista(
                    registos.nestaEtapa,
                    'Ainda sem notas nem fotografias nesta etapa.',
                  ),
                ],
              ],
            );
          },
        ),
        if (widget.emExecucao) ...[
          const SizedBox(height: 16),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _escreverNota,
                  icon: const Icon(Icons.note_add_outlined, size: 16),
                  label: const Text('Nota'),
                ),
              ),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _tirarFotografia,
                  icon: const Icon(Icons.photo_camera_outlined, size: 16),
                  label: const Text('Foto'),
                ),
              ),
            ],
          ),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: widget.aoAbrir,
            child: const Text('Abrir trabalho ›'),
          ),
        ),
      ],
    );
  }
}

// A etapa feita antes da atual (null se a atual for a primeira).
EtapaTrabalho? etapaAnterior(Trabalho trabalho) {
  final atual = trabalho.etapaAtual;
  if (atual == null) return null;
  EtapaTrabalho? anterior;
  for (final etapa in trabalho.etapas) {
    if (etapa.ordem < atual.ordem) anterior = etapa;
  }
  return anterior;
}

// A etapa que vem depois da atual (null se a atual for a última).
EtapaTrabalho? etapaSeguinte(Trabalho trabalho) {
  final atual = trabalho.etapaAtual;
  if (atual == null) return null;
  for (final etapa in trabalho.etapas) {
    if (etapa.ordem > atual.ordem) return etapa;
  }
  return null;
}

// Primeiro nome do colaborador, ou "Por atribuir".
String _primeiroNome(String? nome) {
  if (nome == null || nome.isEmpty) return 'Por atribuir';
  return nome.split(' ').first;
}

// As fotografias já descarregadas, pelo id do ficheiro: não se pedem outra vez
// à API sempre que a secção é aberta ou atualizada. Guardam-se as últimas 30.
final _fotografias = <int, Future<Uint8List>>{};

Future<Uint8List> _descarregar(int ficheiroId) {
  final guardada = _fotografias[ficheiroId];
  if (guardada != null) return guardada;
  if (_fotografias.length >= 30) _fotografias.remove(_fotografias.keys.first);
  final pedido = const ServidorColaborador().descarregarFicheiro(ficheiroId);
  _fotografias[ficheiroId] = pedido;
  // Se falhar, volta a ser pedida da próxima vez.
  pedido.catchError((Object erro) {
    _fotografias.remove(ficheiroId);
    return Uint8List(0);
  });
  return pedido;
}

// A fotografia em grande, por cima de tudo (dá para aproximar com dois dedos).
void _verFotografia(BuildContext context, Uint8List bytes) {
  showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              onPressed: () => Navigator.pop(context),
              tooltip: 'Fechar',
              icon: const Icon(Icons.close),
            ),
          ),
          Flexible(
            child: InteractiveViewer(
              child: Image.memory(
                bytes,
                width: double.infinity,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// Título de uma secção, em maiúsculas e cinzento.
class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: CoresApp.textoSuave,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

// Uma linha "rótulo: valor", com uma segunda linha opcional (detalhe).
class _Linha extends StatelessWidget {
  const _Linha({required this.rotulo, required this.valor, this.detalhe});

  final String rotulo;
  final String valor;
  final String? detalhe;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              rotulo,
              style: const TextStyle(fontSize: 12, color: CoresApp.textoSuave),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  valor,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: CoresApp.textoForte,
                  ),
                ),
                if (detalhe != null)
                  Text(
                    detalhe!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: CoresApp.textoSuave,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Uma nota, ou uma fotografia com a sua nota: a fotografia pequena à esquerda
// (tocar para a ver em grande), o texto, quem a registou e quando. Com várias
// fotografias anexadas, ficam todas por baixo do texto.
class _CaixaRegisto extends StatelessWidget {
  const _CaixaRegisto({required this.registo});

  final RegistoEtapa registo;

  @override
  Widget build(BuildContext context) {
    final texto = registo.texto;
    final fotografias = registo.fotografias;
    final umaFotografia = fotografias.length == 1;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CoresApp.fundo,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (umaFotografia) ...[
            _Miniatura(fotografia: fotografias.single),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  texto ?? 'Fotografia sem nota',
                  style: TextStyle(
                    fontSize: 13,
                    color: texto == null
                        ? CoresApp.textoSuave
                        : CoresApp.textoForte,
                    fontStyle: texto == null
                        ? FontStyle.italic
                        : FontStyle.normal,
                  ),
                ),
                if (fotografias.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final fotografia in fotografias)
                          _Miniatura(fotografia: fotografia),
                      ],
                    ),
                  ),
                for (final nome in registo.outrosAnexos)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.attach_file,
                          size: 14,
                          color: CoresApp.textoSuave,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '$nome · abre-se no site',
                            style: const TextStyle(
                              fontSize: 12,
                              color: CoresApp.textoSuave,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  '${_primeiroNome(registo.autor)} · '
                  '${dataHora(registo.data)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: CoresApp.textoSuave,
                  ),
                ),
                if (registo.porEnviar)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Icon(Icons.schedule, size: 12, color: CoresApp.aviso),
                        SizedBox(width: 4),
                        Text(
                          'À espera de envio',
                          style: TextStyle(fontSize: 11, color: CoresApp.aviso),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Uma fotografia pequena: a que está no telemóvel por enviar, ou a que está na
// API (descarregada uma vez).
class _Miniatura extends StatelessWidget {
  const _Miniatura({required this.fotografia});

  final FotografiaRegisto fotografia;

  Widget _imagem(BuildContext context, Uint8List bytes) {
    return GestureDetector(
      onTap: () => _verFotografia(context, bytes),
      child: Image.memory(
        bytes,
        fit: BoxFit.cover,
        cacheWidth: 192, // 64 pontos em ecrãs com 3 pixels por ponto
        semanticLabel: 'Fotografia',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bytes = fotografia.bytes;
    final ficheiro = fotografia.ficheiro;
    final Widget conteudo;
    if (bytes != null) {
      conteudo = _imagem(context, bytes);
    } else if (ficheiro != null) {
      conteudo = FutureBuilder<Uint8List>(
        future: _descarregar(ficheiro.id),
        builder: (context, estado) {
          if (estado.hasData) return _imagem(context, estado.data!);
          if (estado.hasError) {
            return const Icon(
              Icons.broken_image_outlined,
              color: CoresApp.textoSuave,
            );
          }
          return const Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
      );
    } else {
      // A nota fala da fotografia, mas ela não está na lista de ficheiros.
      conteudo = const Icon(Icons.image_outlined, color: CoresApp.textoSuave);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 64,
        height: 64,
        child: ColoredBox(color: CoresApp.linha, child: conteudo),
      ),
    );
  }
}
