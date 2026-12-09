// Um pedido da clínica para alterar os seus dados (vista vw_alteracao_cliente).
// O laboratório aprova (os dados novos passam para a clínica) ou rejeita, com um motivo.
class PedidoAlteracao {
  const PedidoAlteracao({
    required this.id,
    required this.clienteId,
    required this.estado,
    required this.dataPedido,
    this.motivoRejeicao,
  });

  final int id;
  final int clienteId;
  final String estado; // pendente | aprovado | rejeitado
  final DateTime dataPedido;
  final String? motivoRejeicao;

  // Um pedido tal como vem da API (GET /alteracoes-cliente).
  factory PedidoAlteracao.deJson(Map<String, dynamic> json) {
    return PedidoAlteracao(
      id: json['id'] as int,
      clienteId: json['cliente_id'] as int,
      estado: json['estado'] as String,
      dataPedido: DateTime.parse(json['data_pedido'] as String).toLocal(),
      motivoRejeicao: json['motivo_rejeicao'] as String?,
    );
  }
}
