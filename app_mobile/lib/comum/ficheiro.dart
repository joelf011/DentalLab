import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

// Ficheiros guardados no telemóvel, nas pastas da própria app
// (não é preciso pedir autorização ao utilizador).
//   persistente: true  -> pasta de documentos da app: fica até ser apagado;
//   persistente: false -> pasta temporária: o sistema pode limpá-la.
// Não existe na web (não há pastas).
class Ficheiro {
  const Ficheiro();

  // Grava os bytes com este nome e devolve o ficheiro gravado.
  Future<File> guardar(
    Uint8List bytes,
    String nome, {
    bool persistente = false,
  }) async {
    final pasta = persistente
        ? await getApplicationDocumentsDirectory()
        : await getTemporaryDirectory();
    final ficheiro = File('${pasta.path}/$nome');
    return ficheiro.writeAsBytes(bytes, flush: true);
  }

  Future<Uint8List> ler(String caminho) => File(caminho).readAsBytes();

  Future<void> apagar(String caminho) async {
    final ficheiro = File(caminho);
    if (await ficheiro.exists()) await ficheiro.delete();
  }
}
