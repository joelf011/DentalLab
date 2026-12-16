// Um ficheiro interno de um trabalho (vista vw_ficheiro), por exemplo uma
// fotografia tirada pelo colaborador numa etapa. A clínica não o vê.
class FicheiroTrabalho {
  const FicheiroTrabalho({
    required this.id,
    required this.nome,
    required this.tipo,
    required this.carregadoPor,
    required this.dataCarregamento,
  });

  // Um ficheiro tal como vem da API (GET /trabalhos/:id/ficheiros).
  // A data vem em UTC: o toLocal() passa para a hora do telemóvel.
  factory FicheiroTrabalho.deJson(Map<String, dynamic> json) {
    return FicheiroTrabalho(
      id: json['id'] as int,
      nome: json['nome'] as String,
      tipo: json['tipo'] as String,
      carregadoPor: json['carregado_por'] as String? ?? '',
      dataCarregamento: DateTime.parse(
        json['data_carregamento'] as String,
      ).toLocal(),
    );
  }

  final int id;
  final String nome; // o nome com que foi enviado (ex.: foto_1765280000000.jpg)
  final String tipo; // STL, Fotografia, Documento ou Outro
  final String carregadoPor;
  final DateTime dataCarregamento;

  bool get eFotografia => tipo == 'Fotografia';
}
