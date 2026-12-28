// Modelos da vista da clínica, iguais às vistas da base de dados:
// Encomenda = vw_ordem_trabalho, TrabalhoEncomenda = vw_trabalho,
// Comentario = comentário associado à ordem (partilhado com a clínica).
// A clínica não vê as etapas (são internas do laboratório): só quantas já estão
// feitas, para a percentagem do progresso.

// Estados da ordem (tabela estado_ordem).
const estadosOrdem = [
  'Em avaliação',
  'Rejeitado',
  'Por iniciar',
  'Em processamento',
  'Em espera',
  'Em prova',
  'Concluído',
  'Entregue',
];

class Encomenda {
  const Encomenda({
    required this.id,
    required this.clienteId,
    required this.estado,
    required this.medico,
    required this.dataCriacao,
    required this.natureza,
    this.paciente,
    this.sexoPaciente,
    this.idadePaciente,
    this.dataProximaConsulta,
    this.observacoes,
    this.prazoEntrega,
    this.dataAceitacao,
    this.dataInicio,
    this.dataConclusao,
    this.dataEntrega,
    this.motivoEspera,
    this.motivoRejeicao,
    this.trabalhos = const [],
    this.comentarios = const [],
    this.etapasConcluidas = 0,
    this.etapasTotal = 0,
  });

  final int id;
  final int clienteId;
  final String estado; // um de estadosOrdem
  final String medico; // nome_medico_responsavel
  final DateTime dataCriacao;
  final String natureza; // FISICO | DIGITAL (vale para todos os trabalhos)
  final String? paciente; // nome_paciente
  final String? sexoPaciente; // M | F
  final int? idadePaciente;
  final DateTime? dataProximaConsulta;
  final String? observacoes;
  final DateTime? prazoEntrega;
  final DateTime? dataAceitacao;
  final DateTime? dataInicio;
  final DateTime? dataConclusao;
  final DateTime? dataEntrega;
  final String? motivoEspera;
  final String? motivoRejeicao;
  final List<TrabalhoEncomenda> trabalhos;
  final List<Comentario> comentarios;
  final int etapasConcluidas; // etapas feitas, somando todos os trabalhos
  final int etapasTotal; // total de etapas de todos os trabalhos

  // A percentagem que a clínica vê: as etapas já concluídas (igual ao site).
  // Concluída, entregue ou rejeitada: 100.
  int get percentagem {
    if (['Concluído', 'Entregue', 'Rejeitado'].contains(estado)) return 100;
    if (etapasTotal == 0) return 0;
    return (etapasConcluidas * 100 / etapasTotal).round();
  }

  // Uma ordem tal como vem da API (GET /ordens e GET /ordens/:id, vista vw_ordem_trabalho).
  // Os comentários vêm à parte (GET /ordens/:id/comentarios): passam-se em comentarios.
  factory Encomenda.deJson(
    Map<String, dynamic> json, {
    List<Comentario> comentarios = const [],
  }) {
    return Encomenda(
      id: json['id'] as int,
      clienteId: json['cliente_id'] as int,
      estado: json['estado'] as String,
      medico: json['nome_medico_responsavel'] as String,
      dataCriacao: _data(json['data_criacao'])!,
      natureza: json['natureza'] as String,
      paciente: json['nome_paciente'] as String?,
      sexoPaciente: json['sexo_paciente'] as String?,
      idadePaciente: json['idade_paciente'] as int?,
      dataProximaConsulta: _data(json['data_proxima_consulta']),
      observacoes: json['observacoes'] as String?,
      prazoEntrega: _data(json['prazo_entrega']),
      dataAceitacao: _data(json['data_aceitacao']),
      dataInicio: _data(json['data_inicio']),
      dataConclusao: _data(json['data_conclusao']),
      dataEntrega: _data(json['data_entrega']),
      motivoEspera: json['motivo_espera'] as String?,
      motivoRejeicao: json['motivo_rejeicao'] as String?,
      trabalhos: [
        for (final trabalho in (json['trabalhos'] as List? ?? const []))
          TrabalhoEncomenda.deJson(trabalho as Map<String, dynamic>),
      ],
      comentarios: comentarios,
      etapasConcluidas: json['etapas_concluidas'] as int? ?? 0,
      etapasTotal: json['etapas_total'] as int? ?? 0,
    );
  }

  // Texto curto dos trabalhos, para os cartões: "Coroa" ou "Coroa + 1".
  String get resumoTrabalhos {
    if (trabalhos.isEmpty) return 'Sem trabalhos';
    if (trabalhos.length == 1) return trabalhos.first.tipoTrabalho;
    return '${trabalhos.first.tipoTrabalho} + ${trabalhos.length - 1}';
  }

  // Histórico a partir das datas da ordem, do mais antigo ao mais recente.
  List<EventoEncomenda> get historico {
    final eventos = [
      EventoEncomenda(descricao: 'Encomenda criada', data: dataCriacao),
    ];
    if (dataAceitacao != null) {
      eventos.add(
        EventoEncomenda(
          descricao: 'Aceite pelo laboratório',
          data: dataAceitacao!,
        ),
      );
    }
    if (dataInicio != null) {
      eventos.add(
        EventoEncomenda(descricao: 'Produção iniciada', data: dataInicio!),
      );
    }
    if (dataConclusao != null) {
      eventos.add(
        EventoEncomenda(descricao: 'Encomenda concluída', data: dataConclusao!),
      );
    }
    if (dataEntrega != null) {
      eventos.add(
        EventoEncomenda(descricao: 'Encomenda entregue', data: dataEntrega!),
      );
    }
    return eventos;
  }
}

// Um trabalho dentro da encomenda (a natureza é a da encomenda).
class TrabalhoEncomenda {
  const TrabalhoEncomenda({
    required this.id,
    required this.tipoTrabalho,
    this.cor,
    this.dentes = const [],
  });

  final int id;
  final String tipoTrabalho;
  final String? cor; // escala VITA, ex.: A2
  final List<int> dentes; // numeração FDI

  // Um trabalho da lista "trabalhos" de uma ordem da API.
  factory TrabalhoEncomenda.deJson(Map<String, dynamic> json) {
    return TrabalhoEncomenda(
      id: json['id'] as int,
      tipoTrabalho: json['tipo_trabalho'] as String,
      cor: json['cor'] as String?,
      dentes: [
        for (final dente in (json['dentes'] as List? ?? const [])) dente as int,
      ],
    );
  }
}

// Comentário trocado entre a clínica e o laboratório sobre a encomenda.
class Comentario {
  const Comentario({
    required this.id,
    required this.autor,
    required this.conteudo,
    required this.dataCriacao,
    this.daClinica = false,
  });

  final int id;
  final String autor;
  final String conteudo;
  final DateTime dataCriacao;
  final bool daClinica;

  // Um comentário tal como vem da API (GET /ordens/:id/comentarios, vista vw_comentario).
  factory Comentario.deJson(Map<String, dynamic> json) {
    return Comentario(
      id: json['id'] as int,
      autor: json['autor'] as String,
      conteudo: json['conteudo'] as String,
      dataCriacao: _data(json['data_criacao'])!,
      daClinica: json['da_clinica'] as bool? ?? false,
    );
  }
}

// Lê uma data da API: as datas com hora vêm em ISO (2026-12-01T10:30:00.000Z) e passam
// para a hora local; os prazos vêm só com o dia (2026-12-01). null fica null.
DateTime? _data(Object? valor) {
  if (valor == null) return null;
  final data = DateTime.parse(valor as String);
  return data.isUtc ? data.toLocal() : data;
}

// Um momento do histórico (calculado a partir das datas da ordem).
class EventoEncomenda {
  const EventoEncomenda({required this.descricao, required this.data});

  final String descricao;
  final DateTime data;
}
