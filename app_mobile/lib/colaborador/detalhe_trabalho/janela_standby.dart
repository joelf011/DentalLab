import 'package:flutter/material.dart';

import 'package:app_mobile/colaborador/dados/servidor_colaborador.dart';
import 'package:app_mobile/colaborador/dados/trabalho.dart';
import 'package:app_mobile/colaborador/detalhe_trabalho/widget_cabecalho_janela.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/widgets/widget_campo_texto.dart';

// Janela "Colocar em standby": a ordem fica "Em espera" com o motivo
// (justificação obrigatória) e a etapa atual fica suspensa.
//
// Abre-se com: mostrarJanelaStandby(context, trabalho)
Future<bool?> mostrarJanelaStandby(BuildContext context, Trabalho trabalho) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: CoresApp.fundo,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => JanelaStandby(trabalho: trabalho),
  );
}

class JanelaStandby extends StatefulWidget {
  const JanelaStandby({super.key, required this.trabalho});

  final Trabalho trabalho;

  @override
  State<JanelaStandby> createState() => _JanelaStandbyState();
}

class _JanelaStandbyState extends State<JanelaStandby> {
  final _servidor = const ServidorColaborador();
  final _formulario = GlobalKey<FormState>();
  late TextEditingController _controladorMotivo;
  bool _aGuardar = false;

  @override
  void initState() {
    super.initState();
    _controladorMotivo = TextEditingController();
  }

  @override
  void dispose() {
    _controladorMotivo.dispose();
    super.dispose();
  }

  void _fechar() {
    Navigator.pop(context, false);
  }

  String? _validarMotivo(String? valor) {
    if (valor == null || valor.trim().isEmpty) {
      return 'A justificação é obrigatória para standby.';
    }
    return null;
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() {
      _aGuardar = true;
    });
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      await _servidor.colocarEmEspera(
        widget.trabalho.ordemTrabalhoId,
        _controladorMotivo.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
      mensageiro.showSnackBar(
        const SnackBar(content: Text('Trabalho colocado em standby')),
      );
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _aGuardar = false;
      });
      final textoErro = erro.toString().replaceFirst('Exception: ', '');
      mensageiro.showSnackBar(SnackBar(content: Text(textoErro)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final etapaAtual = widget.trabalho.etapaAtual?.nome ?? '—';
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
                CabecalhoJanela(
                  titulo: 'Colocar em standby',
                  aoFechar: _fechar,
                ),
                Text(
                  'Etapa atual: $etapaAtual',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Indique o motivo da pausa. A etapa atual fica suspensa, '
                  'sem avançar para a próxima.',
                  style: TextStyle(fontSize: 13, color: CoresApp.textoSuave),
                ),
                const SizedBox(height: 16),
                CampoTexto(
                  etiqueta: 'Justificação obrigatória',
                  controlador: _controladorMotivo,
                  dica:
                      'Explique porque precisa de colocar o trabalho em standby…',
                  linhas: 4,
                  validador: _validarMotivo,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _aGuardar ? null : _guardar,
                    style: FilledButton.styleFrom(
                      backgroundColor: CoresApp.dourado,
                      // texto escuro, como os outros botões dourados (contraste)
                      foregroundColor: CoresApp.textoForte,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Colocar em standby',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
