import 'package:app_mobile/comum/formatar_datas.dart';

// Modelos da vista do colaborador, iguais às vistas da base de dados:
// Trabalho = vw_trabalho + dados da ordem (cliente, estado, prazo),
// EtapaTrabalho = vw_etapa_trabalho.

// Uma etapa da produção de um trabalho.
class EtapaTrabalho {
  const EtapaTrabalho({
    required this.id,
    required this.nome,
    required this.ordem,
    this.responsavelId,
    this.responsavel,
    this.dataInicio,
    this.dataConclusao,
  });

  final int id;
  final String nome;
  final int ordem; // posição na sequência (1, 2, 3, ...)
  final int? responsavelId;
  final String? responsavel; // nome do colaborador
  final DateTime? dataInicio;
  final DateTime? dataConclusao;

  // Igual à coluna "estado" de vw_etapa_trabalho.
  String get estado {
    if (dataConclusao != null) return 'Concluída';
    if (dataInicio != null) return 'Em curso';
    return 'Por iniciar';
  }

  factory EtapaTrabalho.deJson(Map<String, dynamic> json) {
    return EtapaTrabalho(
      id: (json['id'] as num).toInt(),
      nome: (json['nome'] ?? '') as String,
      ordem: ((json['ordem'] ?? 0) as num).toInt(),
      responsavelId: json['responsavel_id'] == null
          ? null
          : (json['responsavel_id'] as num).toInt(),
      responsavel: json['responsavel'] as String?,
      dataInicio: _parseData(json['data_inicio']),
      dataConclusao: _parseData(json['data_conclusao']),
    );
  }
}

// Um trabalho, tal como o laboratório o vê.
class Trabalho {
  const Trabalho({
    required this.id,
    required this.ordemTrabalhoId,
    required this.tipoTrabalho,
    required this.natureza,
    required this.cliente,
    required this.estadoOrdem,
    required this.etapas,
    this.cor,
    this.dentes = const [],
    this.prazoEntrega,
  });

  final int id;
  final int ordemTrabalhoId;
  final String tipoTrabalho;
  final String natureza; // FISICO | DIGITAL
  final String cliente; // nome da clínica
  final String estadoOrdem; // estado da ordem (tabela estado_ordem)
  final List<EtapaTrabalho> etapas; // por ordem
  final String? cor;
  final List<int> dentes;
  final DateTime? prazoEntrega;

  // ── Regras ──

  // Etapa atual: a primeira por concluir (como vw_trabalho_etapa_atual).
  EtapaTrabalho? get etapaAtual {
    for (final etapa in etapas) {
      if (etapa.dataConclusao == null) return etapa;
    }
    return null;
  }

  bool get estaFechado =>
      estadoOrdem == 'Concluído' ||
      estadoOrdem == 'Entregue' ||
      estadoOrdem == 'Rejeitado';

  // Em produção: dá para assumir, iniciar e concluir etapas. A prova clínica não
  // pára a produção: quem inicia ou conclui uma etapa põe a ordem outra vez
  // "Em processamento" (na BD). Em espera (standby), fica parado até se retomar.
  bool get estaEmProducao =>
      estadoOrdem == 'Por iniciar' ||
      estadoOrdem == 'Em processamento' ||
      estadoOrdem == 'Em prova';

  // O standby só se pode pôr fora da prova (da prova, a BD só deixa voltar a
  // "Em processamento").
  bool get podeStandby => estadoOrdem != 'Em prova';

  // Disponível: a ordem está em produção e ninguém assumiu a etapa atual.
  bool get estaDisponivel {
    final etapa = etapaAtual;
    return estaEmProducao && etapa != null && etapa.responsavelId == null;
  }

  // "Os Meus": a etapa atual está atribuída a este colaborador e a ordem está
  // em produção, ou seja, falta iniciá-la ou já está a ser feita (concluir ou
  // standby). Com a ordem em espera não aparece: volta quando for retomada.
  bool eDe(int colaboradorId) =>
      estaEmProducao && etapaAtual?.responsavelId == colaboradorId;

  // O colaborador está a executar a etapa atual (já iniciada).
  bool estaEmExecucaoPor(int colaboradorId) =>
      estaEmProducao &&
      etapaAtual?.responsavelId == colaboradorId &&
      etapaAtual?.dataInicio != null;

  // Faltam 3 dias ou menos (ou já passou) e ainda não está fechado.
  bool get eUrgente =>
      !estaFechado && prazoEntrega != null && diasAte(prazoEntrega!) <= 3;

  factory Trabalho.deJson(Map<String, dynamic> json) {
    final rawEtapas = (json['etapas'] as List?) ?? const [];
    final etapas =
        rawEtapas
            .map(
              (item) =>
                  EtapaTrabalho.deJson(Map<String, dynamic>.from(item as Map)),
            )
            .toList()
          ..sort((a, b) => a.ordem.compareTo(b.ordem));

    final rawDentes = (json['dentes'] as List?) ?? const [];
    final dentes = rawDentes.map((d) => (d as num).toInt()).toList();

    return Trabalho(
      id: (json['id'] as num).toInt(),
      ordemTrabalhoId: ((json['ordem_trabalho_id'] ?? 0) as num).toInt(),
      tipoTrabalho: (json['tipo_trabalho'] ?? '') as String,
      natureza: (json['natureza'] ?? '') as String,
      cliente: (json['cliente'] ?? '') as String,
      estadoOrdem: (json['estado_ordem'] ?? '') as String,
      etapas: etapas,
      cor: json['cor'] as String?,
      dentes: dentes,
      prazoEntrega: _parseData(json['prazo_entrega']),
    );
  }
}

DateTime? _parseData(Object? valor) {
  if (valor == null) return null;
  if (valor is DateTime) return valor;
  return DateTime.tryParse(valor.toString());
}
