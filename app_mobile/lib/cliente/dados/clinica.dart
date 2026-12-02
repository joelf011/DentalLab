// Uma clínica (vista vw_cliente da base de dados).
class Clinica {
  const Clinica({
    required this.id,
    required this.nome,
    this.nif,
    this.moradaFaturacao,
    this.email,
    this.telefone,
    this.ativo = true,
  });

  final int id;
  final String nome;
  final String? nif;
  final String? moradaFaturacao;
  final String? email;
  final String? telefone;
  final bool ativo;

  // Uma clínica tal como vem da API (GET /clientes/:id).
  factory Clinica.deJson(Map<String, dynamic> json) {
    return Clinica(
      id: json['id'] as int,
      nome: json['nome'] as String,
      nif: json['nif'] as String?,
      moradaFaturacao: json['morada_faturacao'] as String?,
      email: json['email'] as String?,
      telefone: json['telefone'] as String?,
      ativo: json['ativo'] as bool,
    );
  }
}
