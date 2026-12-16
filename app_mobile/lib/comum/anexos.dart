// Os anexos das notas. Como no site, cada nota leva uma linha "Anexo: nome"
// por ficheiro que se anexou; o ficheiro fica na encomenda (ou no trabalho).

const marcaAnexo = 'Anexo: ';

// Um ficheiro de uma encomenda ou de um trabalho (GET /ordens/:id/ficheiros
// ou GET /trabalhos/:id/ficheiros). Descarrega-se com GET /ficheiros/:id.
class FicheiroAnexo {
  const FicheiroAnexo({required this.id, required this.nome});

  final int id;
  final String nome;

  factory FicheiroAnexo.deJson(Map<String, dynamic> json) {
    return FicheiroAnexo(id: json['id'] as int, nome: json['nome'] as String);
  }
}

// As fotografias abrem-se na app; os outros ficheiros, no site.
bool eFotografia(String nome) {
  final extensao = nome.split('.').last.toLowerCase();
  return ['jpg', 'jpeg', 'png', 'webp', 'heic'].contains(extensao);
}

// Separa o texto da nota (corpo) dos nomes dos anexos.
({String corpo, List<String> anexos}) partirNota(String texto) {
  final linhas = texto.split('\n');
  final corpo = linhas.where((l) => !l.startsWith(marcaAnexo)).join('\n');
  final anexos = [
    for (final l in linhas)
      if (l.startsWith(marcaAnexo)) l.substring(marcaAnexo.length),
  ];
  return (corpo: corpo.trim(), anexos: anexos);
}

// O ficheiro com este nome (se houver vários, o mais recente).
FicheiroAnexo? ficheiroComNome(List<FicheiroAnexo> ficheiros, String nome) {
  for (final ficheiro in ficheiros.reversed) {
    if (ficheiro.nome == nome) return ficheiro;
  }
  return null;
}
