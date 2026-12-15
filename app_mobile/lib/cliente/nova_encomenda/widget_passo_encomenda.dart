import 'package:flutter/material.dart';

import 'package:app_mobile/comum/formatar_datas.dart';
import 'package:app_mobile/comum/tema/cores_app.dart';
import 'package:app_mobile/comum/validacoes.dart';
import 'package:app_mobile/comum/widgets/widget_campo_texto.dart';

String? validarSexo(String? sexo) =>
    sexo == null || sexo == 'M' || sexo == 'F' ? null : 'Selecione M ou F.';

// A natureza é obrigatória: a clínica escolhe-a (não há valor por omissão).
String? validarNatureza(String? natureza) =>
    natureza == 'FISICO' || natureza == 'DIGITAL'
    ? null
    : 'Selecione a natureza da encomenda.';

// O dia de hoje, sem as horas.
DateTime hojeSemHoras() {
  final agora = DateTime.now();
  return DateTime(agora.year, agora.month, agora.day);
}

// A próxima consulta é obrigatória e não pode já ter passado.
String? validarProximaConsulta(DateTime? data) {
  if (data == null) return 'Indique a data da próxima consulta.';
  return data.isBefore(hojeSemHoras())
      ? 'Use uma data de hoje em diante.'
      : null;
}

class PassoEncomenda extends StatefulWidget {
  const PassoEncomenda({
    super.key,
    required this.chaveFormulario,
    required this.natureza,
    required this.aoMudarNatureza,
    required this.medico,
    required this.identificacao,
    required this.idade,
    required this.sexo,
    required this.aoMudarSexo,
    required this.proximaConsulta,
    required this.aoMudarProximaConsulta,
  });

  final GlobalKey<FormState> chaveFormulario;
  final String? natureza; // FISICO | DIGITAL
  final ValueChanged<String?> aoMudarNatureza;
  final TextEditingController medico;
  final TextEditingController identificacao;
  final TextEditingController idade;
  final String? sexo;
  final ValueChanged<String?> aoMudarSexo;
  final DateTime? proximaConsulta;
  final ValueChanged<DateTime> aoMudarProximaConsulta;

  @override
  State<PassoEncomenda> createState() => _PassoEncomendaState();
}

class _PassoEncomendaState extends State<PassoEncomenda> {
  String? _validarNome(String? valor) =>
      (valor?.trim().length ?? 0) > 150 ? 'Use até 150 caracteres.' : null;

  String? _validarIdade(String? valor) {
    if (valor == null || valor.trim().isEmpty) return null;
    final idade = int.tryParse(valor.trim(), radix: 10);
    if (idade == null || idade < 0 || idade > 130) {
      return 'Use uma idade de 0 a 130.';
    }
    return null;
  }

  // Abre o calendário: só deixa escolher de hoje até daqui a 2 anos.
  Future<void> _escolherProximaConsulta(FormFieldState<DateTime> campo) async {
    final hoje = hojeSemHoras();
    final atual = campo.value;
    final data = await showDatePicker(
      context: context,
      helpText: 'Próxima consulta',
      initialDate: atual == null || atual.isBefore(hoje) ? hoje : atual,
      firstDate: hoje,
      lastDate: DateTime(hoje.year + 2, hoje.month, hoje.day),
    );
    if (data == null || !campo.mounted) return;
    campo.didChange(data);
    // Se o campo já mostrava um erro, volta a validar para o tirar.
    if (campo.hasError) campo.validate();
    widget.aoMudarProximaConsulta(data);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: widget.chaveFormulario,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 20,
        children: [
          // O mesmo texto do site (nova encomenda, passo 1)
          const Text(
            'Indique a natureza da encomenda, os dados essenciais para '
            'identificar o paciente e a data da próxima consulta.',
            style: TextStyle(height: 1.6, color: CoresApp.texto),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const EtiquetaCampo('Natureza da encomenda'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: widget.natureza,
                validator: validarNatureza,
                isExpanded: true,
                hint: const Text('Selecionar…'),
                // FISICO | DIGITAL, como na base de dados (ordem_trabalho.natureza).
                items: const [
                  DropdownMenuItem(value: 'FISICO', child: Text('Físico')),
                  DropdownMenuItem(value: 'DIGITAL', child: Text('Digital')),
                ],
                onChanged: widget.aoMudarNatureza,
              ),
            ],
          ),
          CampoTexto(
            etiqueta: 'Médico responsável',
            controlador: widget.medico,
            dica: 'Nome do médico responsável por esta encomenda',
            validador: (valor) =>
                validarObrigatorio(valor) ?? _validarNome(valor),
          ),
          CampoTexto(
            etiqueta: 'Identificação',
            controlador: widget.identificacao,
            dica: 'Nome, referência ou código interno',
            validador: _validarNome,
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(
                child: CampoTexto(
                  etiqueta: 'Idade',
                  controlador: widget.idade,
                  dica: 'Anos',
                  teclado: TextInputType.number,
                  validador: _validarIdade,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const EtiquetaCampo('Sexo'),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: widget.sexo,
                      validator: validarSexo,
                      isExpanded: true,
                      hint: const Text('Selecionar…'),
                      // M | F, como na base de dados (sexo_paciente).
                      items: const [
                        DropdownMenuItem(value: 'M', child: Text('Masculino')),
                        DropdownMenuItem(value: 'F', child: Text('Feminino')),
                      ],
                      onChanged: widget.aoMudarSexo,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const EtiquetaCampo('Próxima consulta'),
              const SizedBox(height: 8),
              FormField<DateTime>(
                initialValue: widget.proximaConsulta,
                validator: validarProximaConsulta,
                builder: (campo) => InkWell(
                  onTap: () => _escolherProximaConsulta(campo),
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    isEmpty: campo.value == null,
                    decoration: InputDecoration(
                      hintText: 'Selecionar…',
                      // como no site: "A partir de hoje (10/12/2026)."
                      helperText:
                          'A partir de hoje (${dataCompleta(hojeSemHoras())}).',
                      errorText: campo.errorText,
                      suffixIcon: const Icon(
                        Icons.calendar_today_outlined,
                        color: CoresApp.textoSuave,
                      ),
                    ),
                    child: Text(
                      campo.value == null ? '' : dataCompleta(campo.value!),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
