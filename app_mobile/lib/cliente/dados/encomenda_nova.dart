import 'dart:typed_data';

// Dados preenchidos na Nova encomenda, antes de serem enviados
// (POST /api/ordens e POST /api/ordens/:id/trabalhos).

const extensoesAnexo = [
  'stl',
  'zip',
  'ply',
  'obj',
  'jpg',
  'jpeg',
  'png',
  'heic',
  'webp',
  'pdf',
];
const limiteAnexo = 50 * 1024 * 1024;
String? validarAnexo(String nome, int tamanho) {
  if (!nome.contains('.') ||
      !extensoesAnexo.contains(nome.split('.').last.toLowerCase())) {
    return 'Formato não permitido: $nome';
  }
  return tamanho > limiteAnexo ? '$nome excede 50 MB.' : null;
}

class Anexo {
  const Anexo(this.nome, this.bytes);
  final String nome;
  final Uint8List bytes;
  String get tipo => switch (nome.split('.').last.toLowerCase()) {
    'stl' => 'STL',
    'jpg' || 'jpeg' || 'png' || 'heic' || 'webp' => 'Fotografia',
    'pdf' => 'Documento',
    _ => 'Outro',
  };
}

// Um tipo de trabalho do catálogo (vista vw_tipo_trabalho).
class TipoTrabalho {
  const TipoTrabalho({
    required this.id,
    required this.nome,
    this.descricao,
    this.natureza = 'FISICO',
  });
  final String natureza;
  factory TipoTrabalho.deJson(Map<String, dynamic> json) => TipoTrabalho(
    id: json['id'],
    nome: json['nome'],
    descricao: json['descricao'],
    natureza: json['natureza'] ?? 'FISICO',
  );

  final int id;
  final String nome;
  final String? descricao;
}

// A encomenda (ordem_trabalho): um paciente com um ou mais trabalhos.
// Os ficheiros e as fotografias ficam ligados à ordem, para a clínica
// continuar a vê-los (os ficheiros de um trabalho são internos do laboratório).
class EncomendaNova {
  const EncomendaNova({
    required this.medico,
    required this.trabalhos,
    this.paciente,
    this.sexoPaciente,
    this.idadePaciente,
    this.dataProximaConsulta,
    this.observacoes,
    this.ficheiros = const [],
    this.fotografias = const [],
  });

  final String medico; // nome_medico_responsavel (obrigatório)
  final String? paciente; // nome_paciente
  final String? sexoPaciente; // M | F
  final int? idadePaciente; // 0 a 130
  final DateTime? dataProximaConsulta;
  final String? observacoes;
  final List<TrabalhoNovo> trabalhos;
  final List<Anexo> ficheiros;
  final List<Anexo> fotografias;
  Map<String, dynamic> paraJson() {
    if (trabalhos.isEmpty) {
      throw ArgumentError('Indique pelo menos um trabalho.');
    }
    return {
      'nome_medico_responsavel': medico.trim(),
      if (paciente?.trim().isNotEmpty == true)
        'nome_paciente': paciente!.trim(),
      if (sexoPaciente != null) 'sexo_paciente': sexoPaciente,
      if (idadePaciente != null) 'idade_paciente': idadePaciente,
      if (dataProximaConsulta != null)
        'data_proxima_consulta': dataProximaConsulta!
            .toIso8601String()
            .split('T')
            .first,
      if (observacoes != null) 'observacoes': observacoes,
      'trabalhos': [
        for (final trabalho in trabalhos)
          {
            'tipo_trabalho_id': trabalho.tipo.id,
            'natureza': trabalho.natureza,
            if (trabalho.cor != null) 'cor': trabalho.cor,
            'dentes': trabalho.dentes,
          },
      ],
    };
  }
}

// Um trabalho dentro da encomenda (tabela trabalho).
class TrabalhoNovo {
  const TrabalhoNovo({
    required this.tipo,
    required this.natureza,
    this.cor,
    this.dentes = const [],
  });

  final TipoTrabalho tipo;
  final String natureza; // FISICO | DIGITAL
  final String? cor; // até 10 caracteres, ex.: A2
  final List<int> dentes; // numeração FDI
}
