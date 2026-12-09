import 'package:flutter/material.dart';

import 'package:app_mobile/cliente/dados/encomenda_nova.dart';
import 'package:app_mobile/cliente/nova_encomenda/rascunho_trabalho.dart';
import 'package:app_mobile/cliente/nova_encomenda/widget_zona_ficheiros.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_campo_texto.dart';
import 'package:app_mobile/comum/widgets/widget_odontograma.dart';

class FormularioTrabalho extends StatefulWidget {
  const FormularioTrabalho({
    super.key,
    required this.numero,
    required this.validar,
    required this.trabalho,
    required this.tipos,
    required this.aoMudar,
    required this.aoRemover,
  });

  final int numero;
  final bool validar;
  final RascunhoTrabalho trabalho;
  final List<TipoTrabalho> tipos;
  final VoidCallback aoMudar;
  final ValueChanged<RascunhoTrabalho> aoRemover;

  @override
  State<FormularioTrabalho> createState() => _FormularioTrabalhoState();
}

class _FormularioTrabalhoState extends State<FormularioTrabalho> {
  late TextEditingController _cor;
  late TextEditingController _descricao;
  bool _aberto = true;
  bool _odontogramaAberto = false;

  @override
  void initState() {
    super.initState();
    _cor = TextEditingController(text: widget.trabalho.cor);
    _descricao = TextEditingController(text: widget.trabalho.descricao);
    _cor.addListener(_guardarTexto);
    _descricao.addListener(_guardarTexto);
  }

  @override
  void dispose() {
    _cor.dispose();
    _descricao.dispose();
    super.dispose();
  }

  void _guardarTexto() {
    widget.trabalho.cor = _cor.text;
    widget.trabalho.descricao = _descricao.text;
    if (widget.validar) setState(() {});
  }

  void _alternar() => setState(() => _aberto = !_aberto);
  void _alternarOdontograma() =>
      setState(() => _odontogramaAberto = !_odontogramaAberto);
  void _remover() => widget.aoRemover(widget.trabalho);

  void _mudarTipo(int? id) {
    if (id == null) return;
    setState(() {
      widget.trabalho.tipo = widget.tipos.firstWhere((tipo) => tipo.id == id);
      widget.trabalho.natureza = widget.trabalho.tipo!.natureza;
    });
    widget.aoMudar();
  }

  void _mudarNatureza(String? natureza) {
    if (natureza == null) return;
    setState(() => widget.trabalho.natureza = natureza);
  }

  void _mudarDentes(List<int> dentes) {
    setState(() => widget.trabalho.dentes = dentes);
  }

  void _mudarFicheiros(Map<String, Anexo> ficheiros) {
    setState(() {
      widget.trabalho.ficheiros
        ..clear()
        ..addAll(ficheiros);
    });
  }

  void _mudarFotografias(Map<String, Anexo> fotografias) {
    setState(() {
      widget.trabalho.fotografias
        ..clear()
        ..addAll(fotografias);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      color: CoresApp.superficie,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: CoresApp.linha),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _alternar,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'TRABALHO ${widget.numero}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: CoresApp.textoSuave,
                                  ),
                                ),
                                Text(
                                  widget.trabalho.tipo?.nome ??
                                      'Selecionar tipo',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            _aberto ? Icons.remove : Icons.add,
                            color: CoresApp.douradoEscuro,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _remover,
                  child: const Text(
                    'Remover',
                    style: TextStyle(color: CoresApp.erro),
                  ),
                ),
              ],
            ),
          ),
          Offstage(
            offstage: !_aberto && !(widget.validar && !widget.trabalho.valido),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  const Divider(),
                  DropdownButtonFormField<int>(
                    initialValue: widget.trabalho.tipo?.id,
                    decoration: InputDecoration(
                      errorText: widget.validar && widget.trabalho.tipo == null
                          ? 'Selecione o tipo de trabalho.'
                          : null,
                      labelText: 'Tipo de trabalho',
                    ),
                    hint: const Text('Selecionar tipo'),
                    isExpanded: true,
                    items: [
                      for (final tipo in widget.tipos)
                        DropdownMenuItem(
                          value: tipo.id,
                          child: Text(tipo.nome),
                        ),
                    ],
                    onChanged: _mudarTipo,
                  ),
                  // A natureza é de cada trabalho (trabalho.natureza).
                  DropdownButtonFormField<String>(
                    key: ValueKey(widget.trabalho.tipo?.id),
                    initialValue:
                        ['FISICO', 'DIGITAL'].contains(widget.trabalho.natureza)
                        ? widget.trabalho.natureza
                        : null,
                    decoration: InputDecoration(
                      labelText: 'Natureza',
                      errorText:
                          widget.validar &&
                              ![
                                'FISICO',
                                'DIGITAL',
                              ].contains(widget.trabalho.natureza)
                          ? 'Selecione a natureza.'
                          : null,
                    ),
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(value: 'FISICO', child: Text('Físico')),
                      DropdownMenuItem(
                        value: 'DIGITAL',
                        child: Text('Digital'),
                      ),
                    ],
                    onChanged: _mudarNatureza,
                  ),
                  OutlinedButton(
                    onPressed: _alternarOdontograma,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Odontograma · ${widget.trabalho.dentes.length} selecionados',
                          ),
                        ),
                        Icon(
                          _odontogramaAberto
                              ? Icons.expand_less
                              : Icons.expand_more,
                        ),
                      ],
                    ),
                  ),
                  if (widget.validar && widget.trabalho.dentes.isEmpty)
                    const Text(
                      'Selecione pelo menos um dente.',
                      style: TextStyle(color: CoresApp.erro),
                    ),
                  if (_odontogramaAberto)
                    Odontograma(
                      selecionados: widget.trabalho.dentes,
                      aoMudar: _mudarDentes,
                    ),
                  CampoTexto(
                    etiqueta: 'Cor',
                    controlador: _cor,
                    dica: 'Ex: A2',
                  ),
                  if (widget.validar && widget.trabalho.cor.trim().length > 10)
                    const Text(
                      'Use até 10 caracteres.',
                      style: TextStyle(color: CoresApp.erro),
                    ),
                  CampoTexto(
                    etiqueta: 'Descrição do trabalho',
                    controlador: _descricao,
                    dica: 'Especificações e indicações para este trabalho...',
                    linhas: 4,
                  ),
                  ZonaFicheiros(
                    fotografias: false,
                    ficheiros: widget.trabalho.ficheiros,
                    aoMudar: _mudarFicheiros,
                  ),
                  ZonaFicheiros(
                    fotografias: true,
                    ficheiros: widget.trabalho.fotografias,
                    aoMudar: _mudarFotografias,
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
