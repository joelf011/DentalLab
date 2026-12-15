import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/cliente/dados/encomenda_nova.dart';
import 'package:app_mobile/cliente/dados/servidor_cliente.dart';
import 'package:app_mobile/cliente/nova_encomenda/rascunho_encomenda.dart';
import 'package:app_mobile/cliente/nova_encomenda/rascunho_trabalho.dart';
import 'package:app_mobile/cliente/nova_encomenda/widget_encomenda_enviada.dart';
import 'package:app_mobile/cliente/nova_encomenda/widget_formulario_trabalho.dart';
import 'package:app_mobile/cliente/nova_encomenda/widget_passo_encomenda.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';

// Nova encomenda: passo 1 (encomenda), passo 2 (trabalhos) e
// "Encomenda enviada". Rota: Rotas.novaEncomenda (abre por cima, sem barra).
//
// Como sair deste ecrã:
//   context.pop(true)  -> encomenda enviada: a app mostra o separador Pedidos
//   context.pop(false) -> cancelada: a app volta ao separador onde estava
//
// rascunho: a encomenda a meio quando o Android fechou a app (ver
// RascunhoEncomenda). A página abre com ela preenchida.
class PaginaNovaEncomenda extends StatefulWidget {
  const PaginaNovaEncomenda({super.key, this.rascunho});

  final RascunhoEncomenda? rascunho;

  @override
  State<PaginaNovaEncomenda> createState() => _PaginaNovaEncomendaState();
}

class _PaginaNovaEncomendaState extends State<PaginaNovaEncomenda> {
  final _servidor = const ServidorCliente();
  final _chaveFormulario = GlobalKey<FormState>();
  late TextEditingController _medico;
  late TextEditingController _identificacao;
  late TextEditingController _idade;
  late Future<List<TipoTrabalho>> _futuroTipos;
  final List<RascunhoTrabalho> _trabalhos = [];
  String? _natureza; // FISICO | DIGITAL (a clínica tem de escolher)
  String? _sexo;
  DateTime? _proximaConsulta; // obrigatória, de hoje em diante
  int _passo = 1;
  bool _aEnviar = false;
  bool _validar = false;
  EnvioEncomenda _envio = EnvioEncomenda();
  String? _erro;

  int? _numero; // número da encomenda enviada
  EncomendaNova? _encomendaEnviada;

  @override
  void initState() {
    super.initState();
    _medico = TextEditingController();
    _identificacao = TextEditingController();
    _idade = TextEditingController();
    _futuroTipos = _servidor.obterTiposTrabalho();
    final rascunho = widget.rascunho;
    if (rascunho == null) {
      _trabalhos.add(RascunhoTrabalho());
    } else {
      _retomar(rascunho);
    }
  }

  // Põe a encomenda como estava quando o Android fechou a app e junta ao
  // trabalho que abriu a câmara a fotografia que entretanto foi tirada.
  void _retomar(RascunhoEncomenda rascunho) {
    _medico.text = rascunho.medico;
    _identificacao.text = rascunho.identificacao;
    _idade.text = rascunho.idade;
    _natureza = rascunho.natureza;
    _sexo = rascunho.sexo;
    _proximaConsulta = rascunho.proximaConsulta;
    _passo = rascunho.passo;
    _trabalhos.addAll(rascunho.trabalhos);
    if (_trabalhos.isEmpty) _trabalhos.add(RascunhoTrabalho());
    final indice = rascunho.trabalhoAberto.clamp(0, _trabalhos.length - 1);
    _juntarFotografiasPerdidas(_trabalhos[indice]);
  }

  // Sem aviso: para quem está a usar, a fotografia aparece como de costume.
  Future<void> _juntarFotografiasPerdidas(RascunhoTrabalho trabalho) async {
    final fotografias = await RascunhoEncomenda.fotografiasPerdidas();
    if (!mounted || fotografias.isEmpty) return;
    setState(() => trabalho.fotografias.addAll(fotografias));
  }

  // Antes de a câmara, a galeria ou os ficheiros abrirem por cima da app.
  // Se o Android fechar a app entretanto, a encomenda não se perde.
  Future<void> _guardarRascunho(RascunhoTrabalho trabalho) async {
    final clinica = Sessao.atual?.clinica;
    if (clinica == null) return;
    await RascunhoEncomenda(
      clinicaId: clinica.id,
      natureza: _natureza,
      medico: _medico.text,
      identificacao: _identificacao.text,
      idade: _idade.text,
      sexo: _sexo,
      proximaConsulta: _proximaConsulta,
      passo: _passo,
      trabalhos: _trabalhos,
      trabalhoAberto: _trabalhos.indexOf(trabalho),
    ).guardar();
  }

  // A câmara, a galeria ou os ficheiros fecharam: a app não foi fechada.
  void _apagarRascunho() => RascunhoEncomenda.apagar();

  @override
  void dispose() {
    _medico.dispose();
    _identificacao.dispose();
    _idade.dispose();
    super.dispose();
  }

  void _cancelar() => context.pop(false);
  void _verEncomendas() => context.pop(true);

  void _voltar() {
    if (_envio.id != null) {
      _verEncomendas();
      return;
    }
    if (_passo == 1) {
      _cancelar();
    } else {
      setState(() => _passo = 1);
    }
  }

  void _aoVoltar(bool saiu, bool? resultado) {
    if (!saiu && !_aEnviar) _voltar();
  }

  void _continuar() {
    if (!_chaveFormulario.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _passo = 2);
  }

  void _mudarNatureza(String? natureza) => setState(() => _natureza = natureza);
  void _mudarSexo(String? sexo) => setState(() => _sexo = sexo);
  void _mudarProximaConsulta(DateTime data) =>
      setState(() => _proximaConsulta = data);
  void _atualizarTrabalhos() => setState(() {});

  void _adicionarTrabalho() {
    setState(() => _trabalhos.add(RascunhoTrabalho()));
  }

  void _removerTrabalho(RascunhoTrabalho trabalho) {
    setState(() {
      _trabalhos.remove(trabalho);
      if (_trabalhos.isEmpty) _trabalhos.add(RascunhoTrabalho());
    });
  }

  void _repetirCarregamento() {
    setState(() {
      _futuroTipos = _servidor.obterTiposTrabalho();
    });
  }

  Future<void> _enviar() async {
    if (_aEnviar) return;
    setState(() {
      _validar = true;
      _erro = null;
    });
    if (_trabalhos.isEmpty || _trabalhos.any((t) => !t.valido)) return;
    FocusScope.of(context).unfocus();
    // A clínica é a de quem tem sessão: o servidor sabe quem é.
    final encomenda = EncomendaNova(
      natureza: _natureza!,
      medico: _medico.text.trim(),
      paciente: _identificacao.text.trim(),
      idadePaciente: int.tryParse(_idade.text.trim()),
      sexoPaciente: _sexo,
      dataProximaConsulta: _proximaConsulta!,
      observacoes: juntarDescricoes(_trabalhos),
      trabalhos: _trabalhos
          .map((trabalho) => trabalho.paraTrabalhoNovo())
          .toList(),
      ficheiros: juntarFicheiros(_trabalhos),
      fotografias: juntarFotografias(_trabalhos),
    );
    setState(() => _aEnviar = true);
    try {
      final numero = await _servidor.enviarEncomenda(encomenda, envio: _envio);
      if (!mounted) return;
      setState(() {
        _numero = numero;
        _encomendaEnviada = encomenda;
      });
    } catch (erro) {
      if (!mounted) return;
      setState(() => _erro = erro.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _aEnviar = false);
    }
  }

  void _novaEncomenda() {
    _medico.clear();
    _identificacao.clear();
    _idade.clear();
    setState(() {
      _natureza = null;
      _sexo = null;
      _proximaConsulta = null;
      _passo = 1;
      _numero = null;
      _validar = false;
      _erro = null;
      _envio = EnvioEncomenda();
      _encomendaEnviada = null;
      _trabalhos
        ..clear()
        ..add(RascunhoTrabalho());
    });
  }

  Widget _passoTrabalhos() {
    return FutureBuilder<List<TipoTrabalho>>(
      future: _futuroTipos,
      builder: (context, snapshot) {
        if (snapshot.hasError || (snapshot.hasData && snapshot.data!.isEmpty)) {
          return Column(
            children: [
              const Text('Não foi possível carregar os tipos de trabalho.'),
              TextButton(
                onPressed: _repetirCarregamento,
                child: const Text('Tentar novamente'),
              ),
            ],
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (indice, trabalho) in _trabalhos.indexed)
              FormularioTrabalho(
                key: ObjectKey(trabalho),
                numero: indice + 1,
                validar: _validar,
                trabalho: trabalho,
                tipos: snapshot.data!,
                aoMudar: _atualizarTrabalhos,
                aoRemover: _removerTrabalho,
                aoSairDaApp: _guardarRascunho,
                aoVoltarAApp: _apagarRascunho,
              ),
            OutlinedButton.icon(
              onPressed: _adicionarTrabalho,
              icon: const Icon(Icons.add),
              label: const Text('Adicionar trabalho'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final enviada = _numero != null;
    final podeEnviar = !_aEnviar && _trabalhos.isNotEmpty;
    return PopScope<bool>(
      canPop: !_aEnviar && (_passo == 1 || enviada),
      onPopInvokedWithResult: _aoVoltar,
      child: Scaffold(
        appBar: enviada
            ? null
            : AppBar(
                leading: IconButton(
                  tooltip: 'Voltar',
                  onPressed: _aEnviar ? null : _voltar,
                  icon: const Icon(Icons.arrow_back),
                ),
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PASSO $_passo DE 2',
                      style: const TextStyle(
                        fontSize: 10,
                        color: CoresApp.textoSuave,
                      ),
                    ),
                    Text(
                      _passo == 1 ? 'Encomenda' : 'Detalhes do Trabalho',
                      style: const TextStyle(fontFamily: 'serif', fontSize: 18),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    tooltip: 'Cancelar',
                    onPressed: _aEnviar
                        ? null
                        : (_envio.id == null ? _cancelar : _verEncomendas),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
        body: SafeArea(
          child: enviada
              ? EncomendaEnviada(
                  numero: _numero!,
                  encomenda: _encomendaEnviada!,
                  aoVerEncomendas: _verEncomendas,
                  aoNovaEncomenda: _novaEncomenda,
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      child: Row(
                        spacing: 6,
                        children: [
                          for (var indice = 1; indice <= 2; indice++)
                            Expanded(
                              child: Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color: indice <= _passo
                                      ? CoresApp.dourado
                                      : CoresApp.linha,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: AbsorbPointer(
                        absorbing: _aEnviar || _envio.id != null,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          child: _passo == 1
                              ? PassoEncomenda(
                                  chaveFormulario: _chaveFormulario,
                                  natureza: _natureza,
                                  aoMudarNatureza: _mudarNatureza,
                                  medico: _medico,
                                  identificacao: _identificacao,
                                  idade: _idade,
                                  sexo: _sexo,
                                  aoMudarSexo: _mudarSexo,
                                  proximaConsulta: _proximaConsulta,
                                  aoMudarProximaConsulta: _mudarProximaConsulta,
                                )
                              : _passoTrabalhos(),
                        ),
                      ),
                    ),
                    if (_passo == 2 && _erro != null)
                      Text(
                        _envio.id == null
                            ? _erro!
                            : 'Encomenda ${_envio.id} criada. Falha nos anexos: $_erro',
                        style: const TextStyle(color: CoresApp.erro),
                      ),
                    Container(
                      width: double.infinity,
                      color: CoresApp.superficie,
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                      child: FilledButton(
                        onPressed: _passo == 1
                            ? _continuar
                            : (podeEnviar ? _enviar : null),
                        child: _aEnviar
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                _passo == 1
                                    ? 'Continuar'
                                    : _envio.id != null
                                    ? 'Reenviar anexos pendentes'
                                    : 'Enviar Encomenda · ${_trabalhos.length} ${_trabalhos.length == 1 ? 'trabalho' : 'trabalhos'}',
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
