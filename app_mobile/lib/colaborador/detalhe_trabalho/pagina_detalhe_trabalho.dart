import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/colaborador/dados/nota_trabalho.dart';
import 'package:app_mobile/colaborador/dados/servidor_colaborador.dart';
import 'package:app_mobile/colaborador/dados/trabalho.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/janela_concluir_etapa.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/janela_fotografia.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/janela_nota.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/janela_standby.dart';
import 'package:app_mobile/comum/anexos.dart';
import 'package:app_mobile/comum/formatar_datas.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_etiqueta_estado.dart';
import 'package:app_mobile/comum/widgets/widget_etiqueta_prazo.dart';
import 'package:app_mobile/comum/widgets/widget_pagina_atualizavel.dart';
import 'package:app_mobile/comum/widgets/widget_texto_nota.dart';
import 'package:app_mobile/configuracao.dart';

// Ecrã de execução de um trabalho (colaborador): etapa ativa, etapas do
// processo e ações (Assumir Etapa, nota, fotografia, standby, Concluir Etapa).
// Rota: Rotas.detalheTrabalho (extra: Trabalho).
// Quem tem sessão: Sessao.atual!.id (para saber se pode assumir ou concluir).
class PaginaDetalheTrabalho extends StatefulWidget {
  const PaginaDetalheTrabalho({super.key, required this.trabalho});

  final Trabalho trabalho;

  @override
  State<PaginaDetalheTrabalho> createState() => _PaginaDetalheTrabalhoState();
}

class _PaginaDetalheTrabalhoState extends State<PaginaDetalheTrabalho> {
  final _servidor = const ServidorColaborador();
  late Trabalho _trabalho;
  bool _aAssumir = false;
  bool _houveAlteracao = false;
  // As notas internas do trabalho (com as de transição) e os ficheiros internos
  // (para abrir as fotografias anexadas às notas)
  List<NotaTrabalho> _notas = [];
  List<FicheiroAnexo> _ficheiros = [];

  @override
  void initState() {
    super.initState();
    _trabalho = widget.trabalho;
    _carregarNotas();
  }

  Future<void> _carregarNotas() async {
    try {
      // Os dois pedidos ao mesmo tempo
      final (notas, ficheiros) = await (
        _servidor.obterNotas(_trabalho.id),
        _servidor.obterFicheiros(_trabalho.id),
      ).wait;
      if (!mounted) return;
      setState(() {
        _notas = notas;
        _ficheiros = ficheiros;
      });
    } on Exception {
      // Sem as notas, o resto do trabalho mostra-se na mesma
    }
  }

  void _voltar() {
    context.pop(_houveAlteracao);
  }

  Future<void> _recarregarTrabalho() async {
    await _carregarNotas();
    if (usarDadosDemo) {
      final atual = _trabalho.etapaAtual;
      final sessao = Sessao.atual;
      if (atual != null && sessao != null) {
        final etapasAtualizadas = _trabalho.etapas.map((e) {
          if (e.id == atual.id) {
            return EtapaTrabalho(
              id: e.id,
              nome: e.nome,
              ordem: e.ordem,
              responsavelId: sessao.id,
              responsavel: sessao.nome,
              dataInicio: e.dataInicio ?? DateTime.now(),
              dataConclusao: e.dataConclusao,
            );
          }
          return e;
        }).toList();
        if (!mounted) return;
        setState(() {
          _trabalho = Trabalho(
            id: _trabalho.id,
            ordemTrabalhoId: _trabalho.ordemTrabalhoId,
            tipoTrabalho: _trabalho.tipoTrabalho,
            natureza: _trabalho.natureza,
            cliente: _trabalho.cliente,
            estadoOrdem: 'Em processamento',
            etapas: etapasAtualizadas,
            cor: _trabalho.cor,
            dentes: _trabalho.dentes,
            prazoEntrega: _trabalho.prazoEntrega,
          );
        });
      }
      return;
    }

    final trabalhos = await _servidor.obterTrabalhos();
    if (!mounted) return;
    final encontrado = trabalhos.where((t) => t.id == _trabalho.id).firstOrNull;
    if (encontrado != null) {
      setState(() {
        _trabalho = encontrado;
      });
    }
  }

  // Assume a etapa atual (fica com o colaborador e começa agora).
  Future<void> _assumirEtapa() async {
    final etapa = _trabalho.etapaAtual;
    if (etapa == null) return;
    setState(() {
      _aAssumir = true;
    });
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      await _servidor.assumirEtapa(etapa.id);
      _houveAlteracao = true;
      await _recarregarTrabalho();
      if (!mounted) return;
      setState(() {
        _aAssumir = false;
      });
      mensageiro.showSnackBar(
        const SnackBar(content: Text('Etapa atual iniciada')),
      );
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _aAssumir = false;
      });
      final textoErro = erro.toString().replaceFirst('Exception: ', '');
      mensageiro.showSnackBar(SnackBar(content: Text(textoErro)));
    }
  }

  Future<void> _adicionarNota() async {
    await mostrarJanelaNota(context, _trabalho);
    await _carregarNotas();
  }

  // A fotografia vai com a sua nota: a lista de notas é atualizada.
  Future<void> _adicionarFotografia() async {
    await mostrarJanelaFotografia(context, _trabalho);
    await _carregarNotas();
  }

  Future<void> _colocarEmStandby() async {
    final alterado = await mostrarJanelaStandby(context, _trabalho);
    if (alterado == true && mounted) {
      _houveAlteracao = true;
      await _recarregarTrabalho();
    }
  }

  Future<void> _concluirEtapa() async {
    final alterado = await mostrarJanelaConcluirEtapa(context, _trabalho);
    if (alterado == true && mounted) {
      _houveAlteracao = true;
      await _recarregarTrabalho();
    }
  }

  @override
  Widget build(BuildContext context) {
    final trabalho = _trabalho;
    final etapa = trabalho.etapaAtual;
    final prazo = trabalho.prazoEntrega;
    final eu = Sessao.atual!.id;
    final estaEmExecucao = trabalho.estaEmExecucaoPor(eu);
    // Atribuída a quem tem sessão (pelo administrador ou por quem concluiu a
    // etapa anterior) e ainda por iniciar: o botão chama-se "Iniciar Etapa".
    final porIniciar = trabalho.eDe(eu) && etapa?.dataInicio == null;

    return Scaffold(
      backgroundColor: CoresApp.fundo,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: CoresApp.superficie,
        foregroundColor: CoresApp.textoForte,
        leading: IconButton(
          tooltip: 'Voltar',
          onPressed: _voltar,
          icon: const Icon(Icons.arrow_back),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ordem n.º ${trabalho.ordemTrabalhoId}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: CoresApp.textoSuave,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              trabalho.tipoTrabalho,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: CoresApp.textoForte,
              ),
            ),
          ],
        ),
        actions: [
          if (prazo != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: EtiquetaPrazo(
                  prazo: prazo,
                  estado: trabalho.estadoOrdem,
                ),
              ),
            ),
        ],
      ),
      body: PaginaAtualizavel(
        onRefresh: _recarregarTrabalho,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            // Estado da ordem e clínica
            Row(
              children: [
                EtiquetaEstado(estado: trabalho.estadoOrdem),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    trabalho.cliente,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: CoresApp.textoSuave,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Cartão "Etapa ativa", com a nota de transição da etapa anterior
            if (etapa != null) ...[
              _CartaoEtapaAtiva(etapa: etapa),
              for (final nota in _notasDaEtapaAnterior(trabalho, etapa))
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _CartaoNota(
                    nota: nota,
                    titulo: 'Nota da etapa anterior (${nota.etapa})',
                    ficheiros: _ficheiros,
                  ),
                ),
              const SizedBox(height: 20),
            ],

            // Secção que abre e fecha com todas as etapas
            Card(
              elevation: 0,
              color: CoresApp.superficie,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: CoresApp.linha),
              ),
              margin: EdgeInsets.zero,
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                title: const Text(
                  'Consultar etapas do processo',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: CoresApp.textoForte,
                  ),
                ),
                children: [
                  const Divider(height: 1, thickness: 1, color: CoresApp.linha),
                  for (final etapaDoProcesso in trabalho.etapas)
                    ListTile(
                      dense: true,
                      leading: _iconeDaEtapa(etapaDoProcesso),
                      title: Text(
                        etapaDoProcesso.nome,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Text(
                        _primeiroNome(etapaDoProcesso.responsavel),
                        style: const TextStyle(
                          fontSize: 11,
                          color: CoresApp.textoSuave,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Ações
            const Text(
              'AÇÕES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: CoresApp.textoSuave,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),
            if (trabalho.estaDisponivel || porIniciar)
              FilledButton(
                onPressed: _aAssumir ? null : _assumirEtapa,
                style: FilledButton.styleFrom(
                  backgroundColor: CoresApp.dourado,
                  foregroundColor: CoresApp.textoForte,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  porIniciar
                      ? (_aAssumir ? 'A iniciar...' : 'Iniciar Etapa')
                      : (_aAssumir ? 'A assumir...' : 'Assumir Etapa'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              )
            else if (estaEmExecucao) ...[
              const Text(
                'Notas, fotografias e standby',
                style: TextStyle(fontSize: 13, color: CoresApp.texto),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _BotaoAcao(
                      texto: 'Nota',
                      icone: Icons.note_add,
                      aoPressionar: _adicionarNota,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BotaoAcao(
                      texto: 'Foto',
                      icone: Icons.camera_alt,
                      aoPressionar: _adicionarFotografia,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BotaoAcao(
                      texto: 'Standby',
                      icone: Icons.pause_circle_outline,
                      aoPressionar: _colocarEmStandby,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _concluirEtapa,
                style: FilledButton.styleFrom(
                  backgroundColor: CoresApp.sucesso,
                  foregroundColor: CoresApp.superficie,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Concluir Etapa',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ] else
              const Text(
                'A etapa atual não está atribuída a si.',
                style: TextStyle(fontSize: 13, color: CoresApp.textoSuave),
              ),
            const SizedBox(height: 32),

            // Notas internas do trabalho (só o laboratório as vê)
            const Text(
              'NOTAS DO TRABALHO',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: CoresApp.textoSuave,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),
            if (_notas.isEmpty)
              const Text(
                'Ainda não há notas neste trabalho.',
                style: TextStyle(fontSize: 13, color: CoresApp.textoSuave),
              )
            else
              for (final nota in _notas.reversed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _CartaoNota(
                    nota: nota,
                    titulo: nota.eDeTransicao
                        ? 'Transição · ${nota.etapa}'
                        : 'Nota',
                    ficheiros: _ficheiros,
                  ),
                ),
          ],
        ),
      ),
    );
  }

  // As notas de transição da etapa antes da atual (para quem pega na etapa).
  List<NotaTrabalho> _notasDaEtapaAnterior(
    Trabalho trabalho,
    EtapaTrabalho atual,
  ) {
    final indice = trabalho.etapas.indexWhere((e) => e.id == atual.id);
    if (indice <= 0) return const [];
    final anterior = trabalho.etapas[indice - 1];
    return _notas.where((n) => n.etapaTrabalhoId == anterior.id).toList();
  }

  // ✓ concluída, ◷ em curso, ○ por iniciar.
  Widget _iconeDaEtapa(EtapaTrabalho etapa) {
    return switch (etapa.estado) {
      'Concluída' => const Icon(
        Icons.check_circle,
        color: CoresApp.sucesso,
        size: 20,
      ),
      'Em curso' => const Icon(
        Icons.access_time_filled,
        color: CoresApp.dourado,
        size: 20,
      ),
      _ => const Icon(
        Icons.radio_button_unchecked,
        color: CoresApp.textoSuave,
        size: 20,
      ),
    };
  }
}

// Primeiro nome do colaborador, ou "Por atribuir".
String _primeiroNome(String? nome) {
  if (nome == null || nome.isEmpty) return 'Por atribuir';
  return nome.split(' ').first;
}

// Cartão com borda dourada: nome da etapa atual e quando começou.
class _CartaoEtapaAtiva extends StatelessWidget {
  const _CartaoEtapaAtiva({required this.etapa});

  final EtapaTrabalho etapa;

  @override
  Widget build(BuildContext context) {
    final inicio = etapa.dataInicio;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        border: Border.all(color: CoresApp.dourado, width: 1.5),
        borderRadius: BorderRadius.circular(14),
        color: CoresApp.superficie,
        boxShadow: [
          BoxShadow(
            color: CoresApp.dourado.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'ETAPA ATIVA',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: CoresApp.douradoEscuro,
                  letterSpacing: 0.8,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: CoresApp.douradoClaro,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  etapa.estado,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: CoresApp.douradoEscuro,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            etapa.nome,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: CoresApp.textoForte,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.access_time,
                size: 14,
                color: CoresApp.textoSuave,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  inicio != null
                      ? 'Iniciada em ${dataHora(inicio)}'
                      : 'Ainda por iniciar',
                  style: const TextStyle(
                    fontSize: 12,
                    color: CoresApp.textoSuave,
                  ),
                ),
              ),
              if (etapa.responsavel != null) ...[
                const Text(' • ', style: TextStyle(color: CoresApp.textoSuave)),
                Text(
                  _primeiroNome(etapa.responsavel),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: CoresApp.texto,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// Botão pequeno com ícone (Nota, Foto, Standby).
class _BotaoAcao extends StatelessWidget {
  const _BotaoAcao({
    required this.texto,
    required this.icone,
    required this.aoPressionar,
  });

  final String texto;
  final IconData icone;
  final VoidCallback aoPressionar;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: aoPressionar,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      icon: Icon(icone, size: 16),
      label: Text(texto, style: const TextStyle(fontSize: 12)),
    );
  }
}

// Uma nota do trabalho: título (ex.: "Transição · Gesso"), quem escreveu, quando,
// o texto e os anexos (as fotografias abrem-se na app).
class _CartaoNota extends StatelessWidget {
  const _CartaoNota({
    required this.nota,
    required this.titulo,
    required this.ficheiros,
  });

  final NotaTrabalho nota;
  final String titulo;
  final List<FicheiroAnexo> ficheiros;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: nota.eDeTransicao ? CoresApp.douradoClaro : CoresApp.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CoresApp.linha),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$titulo · ${nota.autor} · ${dataCurtaHora(nota.dataCriacao)}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: CoresApp.douradoEscuro,
            ),
          ),
          const SizedBox(height: 6),
          TextoNota(texto: nota.conteudo, ficheiros: ficheiros),
        ],
      ),
    );
  }
}
