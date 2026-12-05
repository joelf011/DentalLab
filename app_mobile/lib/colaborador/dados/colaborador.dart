// Um utilizador interno do laboratório (vista vw_utilizador):
// Colaborador ou Administrador.
class Colaborador {
  const Colaborador({
    required this.id,
    required this.nome,
    required this.cargo,
    this.email,
    this.ativo = true,
    this.ausente = false,
  });

  final int id;
  final String nome;
  final String cargo; // Colaborador | Administrador
  final String? email;
  final bool ativo;
  final bool ausente; // ausente (férias, baixa...): não recebe etapas

  // Um colaborador tal como vem da API (GET /colaboradores).
  // A API só manda os ativos, e sem o email.
  factory Colaborador.deJson(Map<String, dynamic> json) {
    return Colaborador(
      id: json['id'] as int,
      nome: json['nome'] as String,
      cargo: json['cargo'] as String,
      ausente: json['ausente'] as bool,
    );
  }
}
