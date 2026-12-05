// Uma notificação do sininho (tabela notificacao).
// As mensagens são criadas pelos triggers da base de dados.
class Notificacao {
  const Notificacao({
    required this.id,
    required this.mensagem,
    required this.dataCriacao,
    this.ordemTrabalhoId,
    this.dataLeitura,
  });

  final int id;
  final String mensagem;
  final DateTime dataCriacao;
  final int? ordemTrabalhoId; // encomenda que se abre ao tocar
  final DateTime? dataLeitura;

  bool get lida => dataLeitura != null;

  // Uma notificação tal como vem da API (GET /notificacoes).
  // As datas vêm em UTC (ex.: "2026-12-04T10:30:00.000Z"): o toLocal() passa
  // para a hora do telemóvel.
  factory Notificacao.deJson(Map<String, dynamic> json) {
    final dataLeitura = json['data_leitura'] as String?;
    return Notificacao(
      id: json['id'] as int,
      mensagem: json['mensagem'] as String,
      dataCriacao: DateTime.parse(json['data_criacao'] as String).toLocal(),
      ordemTrabalhoId: json['ordem_trabalho_id'] as int?,
      dataLeitura: dataLeitura == null
          ? null
          : DateTime.parse(dataLeitura).toLocal(),
    );
  }
}
