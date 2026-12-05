import 'package:flutter/material.dart';

import 'package:app_mobile/cliente/dados/clinica.dart';
import 'package:app_mobile/cliente/dados/servidor_cliente.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/validacoes.dart';
import 'package:app_mobile/comum/widgets/widget_campo_texto.dart';

// Janela "Pedir alteração dos dados" (Conta da clínica).
// Os campos começam com os dados atuais; só vão no pedido os que mudarem.
// Os dados só mudam depois de o laboratório aprovar o pedido.
//
// Abre-se com: mostrarJanelaAlteracaoDados(context, clinica)
// Devolve true se o pedido foi enviado.
Future<bool?> mostrarJanelaAlteracaoDados(
  BuildContext context,
  Clinica clinica,
) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (context) => JanelaAlteracaoDados(clinica: clinica),
  );
}

class JanelaAlteracaoDados extends StatefulWidget {
  const JanelaAlteracaoDados({super.key, required this.clinica});

  final Clinica clinica;

  @override
  State<JanelaAlteracaoDados> createState() => _JanelaAlteracaoDadosState();
}

class _JanelaAlteracaoDadosState extends State<JanelaAlteracaoDados> {
  final _servidor = const ServidorCliente();
  final _formulario = GlobalKey<FormState>();
  late TextEditingController _controladorNome;
  late TextEditingController _controladorMorada;
  late TextEditingController _controladorEmail;
  late TextEditingController _controladorTelefone;
  bool _aEnviar = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    final clinica = widget.clinica;
    _controladorNome = TextEditingController(text: clinica.nome);
    _controladorMorada = TextEditingController(text: clinica.moradaFaturacao);
    _controladorEmail = TextEditingController(text: clinica.email);
    _controladorTelefone = TextEditingController(text: clinica.telefone);
  }

  @override
  void dispose() {
    _controladorNome.dispose();
    _controladorMorada.dispose();
    _controladorEmail.dispose();
    _controladorTelefone.dispose();
    super.dispose();
  }

  // O e-mail pode ficar vazio (não muda); se for preenchido, tem de ser válido.
  String? _validarEmail(String? valor) {
    if (valor == null || valor.trim().isEmpty) return null;
    return validarEmail(valor);
  }

  // O valor novo de um campo, ou null se ficou igual ao atual (ou vazio).
  String? _valorNovo(TextEditingController controlador, String? atual) {
    final valor = controlador.text.trim();
    if (valor.isEmpty || valor == (atual ?? '')) return null;
    return valor;
  }

  void _fechar() {
    Navigator.pop(context);
  }

  Future<void> _enviar() async {
    if (!_formulario.currentState!.validate()) return;
    final clinica = widget.clinica;
    final nome = _valorNovo(_controladorNome, clinica.nome);
    final morada = _valorNovo(_controladorMorada, clinica.moradaFaturacao);
    final email = _valorNovo(_controladorEmail, clinica.email);
    final telefone = _valorNovo(_controladorTelefone, clinica.telefone);
    if (nome == null && morada == null && email == null && telefone == null) {
      setState(() {
        _erro = 'Altere pelo menos um dos dados.';
      });
      return;
    }
    setState(() {
      _aEnviar = true;
      _erro = null;
    });
    try {
      await _servidor.pedirAlteracaoDados(
        nome: nome,
        moradaFaturacao: morada,
        email: email,
        telefone: telefone,
      );
      if (!mounted) return;
      final mensageiro = ScaffoldMessenger.of(context);
      Navigator.pop(context, true);
      mensageiro.showSnackBar(
        const SnackBar(
          content: Text('Pedido enviado. O laboratório vai analisá-lo.'),
        ),
      );
    } on Exception catch (erro) {
      if (!mounted) return;
      setState(() {
        _aEnviar = false;
        _erro = erro.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formulario,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Pedir alteração dos dados',
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 18,
                          color: CoresApp.textoForte,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar',
                      onPressed: _fechar,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Text(
                  'Os dados mudam depois de o laboratório aprovar o pedido. '
                  'O NIF não pode ser alterado.',
                  style: TextStyle(fontSize: 12, color: CoresApp.textoSuave),
                ),
                const SizedBox(height: 16),
                CampoTexto(
                  etiqueta: 'Nome da clínica',
                  controlador: _controladorNome,
                  validador: validarObrigatorio,
                ),
                const SizedBox(height: 16),
                CampoTexto(
                  etiqueta: 'Morada de faturação',
                  controlador: _controladorMorada,
                  linhas: 2,
                ),
                const SizedBox(height: 16),
                CampoTexto(
                  etiqueta: 'E-mail',
                  controlador: _controladorEmail,
                  teclado: TextInputType.emailAddress,
                  validador: _validarEmail,
                ),
                const SizedBox(height: 16),
                CampoTexto(
                  etiqueta: 'Telefone',
                  controlador: _controladorTelefone,
                  teclado: TextInputType.phone,
                ),
                if (_erro != null) ...[
                  const SizedBox(height: 16),
                  Text(_erro!, style: const TextStyle(color: CoresApp.erro)),
                ],
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _aEnviar ? null : _fechar,
                        child: const Text('Cancelar'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _aEnviar ? null : _enviar,
                        child: Text(_aEnviar ? 'A enviar...' : 'Enviar pedido'),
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
