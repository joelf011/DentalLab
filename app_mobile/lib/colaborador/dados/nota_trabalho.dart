// Uma nota interna de um trabalho (GET /trabalhos/:id/notas, vista vw_comentario).
// As notas de transição (escritas ao concluir uma etapa) trazem a etapa concluída;
// as notas das fotografias trazem a etapa em que foram tiradas.
class NotaTrabalho {
  const NotaTrabalho({
    required this.id,
    required this.autor,
    required this.conteudo,
    required this.dataCriacao,
    this.etapaTrabalhoId,
    this.etapa,
  });

  final int id;
  final String autor;
  final String conteudo;
  final DateTime dataCriacao;
  final int? etapaTrabalhoId; // null nas notas que não são de uma etapa
  final String? etapa; // o nome dessa etapa

  bool get eDeTransicao => etapaTrabalhoId != null;

  factory NotaTrabalho.deJson(Map<String, dynamic> json) {
    return NotaTrabalho(
      id: json['id'] as int,
      autor: json['autor'] as String,
      conteudo: json['conteudo'] as String,
      dataCriacao: DateTime.parse(json['data_criacao'] as String).toLocal(),
      etapaTrabalhoId: json['etapa_trabalho_id'] as int?,
      etapa: json['etapa'] as String?,
    );
  }
}
