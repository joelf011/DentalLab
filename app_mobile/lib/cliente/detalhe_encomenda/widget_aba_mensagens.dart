import 'package:flutter/material.dart';

import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/cliente/dados/encomenda.dart';
import 'package:app_mobile/cliente/dados/servidor_cliente.dart';
import 'package:app_mobile/comum/anexos.dart';
import 'package:app_mobile/comum/formatar_datas.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_cartao_seccao.dart';
import 'package:app_mobile/comum/widgets/widget_texto_nota.dart';

// Aba "Informação": comentários entre a clínica e o laboratório.
class AbaMensagens extends StatefulWidget {
  const AbaMensagens({super.key, required this.encomenda});

  final Encomenda encomenda;

  @override
  State<AbaMensagens> createState() => _AbaMensagensState();
}

class _AbaMensagensState extends State<AbaMensagens> {
  final _servidor = const ServidorCliente();
  late TextEditingController _controladorComentario;
  late List<Comentario> _comentarios;
  // Os ficheiros da encomenda, para abrir as fotografias anexadas às notas
  List<FicheiroAnexo> _ficheiros = [];
  bool _aEnviar = false;

  @override
  void initState() {
    super.initState();
    _controladorComentario = TextEditingController();
    _comentarios = [...widget.encomenda.comentarios];
    _carregarFicheiros();
  }

  Future<void> _carregarFicheiros() async {
    try {
      final ficheiros = await _servidor.obterFicheiros(widget.encomenda.id);
      if (!mounted) return;
      setState(() {
        _ficheiros = ficheiros;
      });
    } on Exception {
      // Sem a lista, os anexos aparecem só com o nome
    }
  }

  @override
  void dispose() {
    _controladorComentario.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final conteudo = _controladorComentario.text.trim();
    if (conteudo.isEmpty) return;
    setState(() {
      _aEnviar = true;
    });
    try {
      await _servidor.enviarComentario(widget.encomenda.id, conteudo);
    } on Exception catch (erro) {
      // Sem rede ou erro da API: o texto fica no campo para tentar outra vez
      if (!mounted) return;
      setState(() {
        _aEnviar = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(erro.toString().replaceFirst('Exception: ', '')),
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _aEnviar = false;
      _comentarios.add(
        Comentario(
          id: 0,
          autor: Sessao.atual!.nome,
          conteudo: conteudo,
          dataCriacao: DateTime.now(),
          daClinica: true,
        ),
      );
      _controladorComentario.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Nota enviada ao laboratório.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Comunicação com o laboratório',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: CoresApp.textoForte,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Envie informações ou pedidos de alteração relativos a esta encomenda.',
          style: TextStyle(fontSize: 13, color: CoresApp.textoSuave),
        ),
        const SizedBox(height: 16),
        if (_comentarios.isEmpty)
          const CartaoSeccao(
            child: Text(
              'Ainda não existem notas. Pode iniciar a conversa abaixo.',
              style: TextStyle(color: CoresApp.textoSuave),
            ),
          )
        else
          for (final comentario in _comentarios)
            _CartaoComentario(comentario: comentario, ficheiros: _ficheiros),
        const SizedBox(height: 4),
        CartaoSeccao(
          titulo: 'Adicionar nota',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _controladorComentario,
                minLines: 4,
                maxLines: 8,
                textCapitalization: TextCapitalization.sentences,
                onTapOutside: (_) =>
                    FocusManager.instance.primaryFocus?.unfocus(),
                decoration: InputDecoration(
                  hintText: 'Escreva a sua mensagem ao laboratório…',
                  hintStyle: const TextStyle(color: CoresApp.textoSuave),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: CoresApp.linha),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: CoresApp.dourado),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Esta nota fica visível para a clínica e para o laboratório.',
                style: TextStyle(fontSize: 12, color: CoresApp.textoSuave),
              ),
              const SizedBox(height: 16),
              // O botão só fica ativo quando há texto escrito
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _controladorComentario,
                builder: (context, valor, _) {
                  final semTexto = valor.text.trim().isEmpty;
                  return FilledButton(
                    onPressed: _aEnviar || semTexto ? null : _enviar,
                    style: FilledButton.styleFrom(
                      disabledBackgroundColor: CoresApp.dourado.withValues(
                        alpha: 0.35,
                      ),
                      disabledForegroundColor: CoresApp.superficie,
                    ),
                    child: _aEnviar
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Enviar nota'),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// Uma nota da conversa. As da clínica têm fundo dourado claro,
// as do laboratório fundo branco.
class _CartaoComentario extends StatelessWidget {
  const _CartaoComentario({required this.comentario, required this.ficheiros});

  final Comentario comentario;
  final List<FicheiroAnexo> ficheiros;

  @override
  Widget build(BuildContext context) {
    final origem = comentario.daClinica ? 'Clínica' : 'Laboratório';
    // Quando o autor é o próprio "Laboratório", não se repete o nome.
    final autor = comentario.autor == origem
        ? origem
        : '$origem · ${comentario.autor}';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: comentario.daClinica
            ? CoresApp.douradoClaro
            : CoresApp.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CoresApp.linha),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  autor,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: CoresApp.douradoEscuro,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                dataCurtaHora(comentario.dataCriacao),
                style: const TextStyle(
                  fontSize: 11,
                  color: CoresApp.textoSuave,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // O texto e os anexos (as fotografias abrem-se na app)
          TextoNota(texto: comentario.conteudo, ficheiros: ficheiros),
        ],
      ),
    );
  }
}
