import 'dart:typed_data';

import 'package:app_mobile/colaborador/dados/ficheiro_trabalho.dart';
import 'package:app_mobile/colaborador/dados/fotos_pendentes.dart';
import 'package:app_mobile/colaborador/dados/nota_trabalho.dart';

// A nota que acompanha uma fotografia: a descrição escrita pelo colaborador e,
// na última linha, a etapa e o nome da fotografia. Assim também se sabe, no
// backoffice, de que fotografia é cada nota (é esse o nome que aparece nos
// ficheiros do trabalho).
// Ex.: "Bolha junto ao 15.\n\nFotografia da etapa Enceramento: foto_1765280000000.jpg"
String notaDaFotografia(String descricao, String etapa, String nomeFotografia) {
  return '$descricao\n\nFotografia da etapa $etapa: $nomeFotografia';
}

final _linhaDaFotografia = RegExp(r'\n\nFotografia da etapa .*: (\S+)$');

// O que ficou registado numa etapa: uma nota, uma fotografia com a sua nota,
// ou uma fotografia sem nota (enviada antes de a nota ser obrigatória).
class RegistoEtapa {
  const RegistoEtapa({
    required this.data,
    required this.autor,
    this.texto,
    this.nomeFotografia,
    this.fotografia,
    this.bytes,
  });

  // Uma nota da API. Se for a nota de uma fotografia, fica só a descrição e
  // junta-se a fotografia: a que já está na API ou a que ainda está no
  // telemóvel por enviar.
  factory RegistoEtapa.daNota(
    NotaTrabalho nota, {
    Map<String, FicheiroTrabalho> fotografias = const {},
    Map<String, Uint8List> porEnviar = const {},
  }) {
    final linha = _linhaDaFotografia.firstMatch(nota.conteudo);
    final nome = linha?.group(1);
    return RegistoEtapa(
      data: nota.dataCriacao,
      autor: nota.autor,
      texto: linha == null
          ? nota.conteudo
          : nota.conteudo.substring(0, linha.start),
      nomeFotografia: nome,
      fotografia: fotografias[nome],
      bytes: porEnviar[nome],
    );
  }

  final DateTime data;
  final String autor;
  final String? texto; // a nota, ou a descrição da fotografia
  final String? nomeFotografia; // a fotografia descrita por esta nota
  final FicheiroTrabalho? fotografia; // a fotografia na API (descarrega-se)
  final Uint8List? bytes; // a fotografia ainda no telemóvel, por enviar

  bool get temFotografia => nomeFotografia != null || fotografia != null;
}

// As fotografias ainda no telemóvel (FotosPendentes) cuja nota também ainda
// não chegou à API: aparecem logo, com a imagem guardada no telemóvel.
// As outras já têm a nota na API, que vai buscar a imagem a porEnviar.
List<RegistoEtapa> registosPorEnviar(
  List<FotoPendente> fotos,
  Map<String, Uint8List> porEnviar, {
  required String autor,
}) {
  return [
    for (final foto in fotos)
      if (foto.nota == null)
        RegistoEtapa(
          data: foto.criadoEm,
          autor: autor,
          nomeFotografia: foto.nome,
          bytes: porEnviar[foto.nome],
        )
      else if (!foto.notaEnviada)
        RegistoEtapa.daNota(
          NotaTrabalho(
            id: foto.id,
            autor: autor,
            conteudo: foto.nota!,
            dataCriacao: foto.criadoEm,
          ),
          porEnviar: porEnviar,
        ),
  ];
}

// Os registos de uma etapa, do mais antigo para o mais recente: os feitos
// desde que a etapa começou [desde] até a seguinte começar [ate] (sem fim, se
// ate for null).
// As notas de transição trazem a etapa a que pertencem (etapaId): contam só
// nessa etapa, mesmo que a seguinte tenha começado no mesmo instante.
// notas e ficheiros: os do trabalho, vindos da API.
// porEnviar: as fotografias deste trabalho ainda no telemóvel, pelo nome.
// locais: as fotografias por enviar cuja nota também ainda não foi enviada.
List<RegistoEtapa> registosEntre(
  DateTime desde,
  DateTime? ate, {
  required int etapaId,
  required List<NotaTrabalho> notas,
  required List<FicheiroTrabalho> ficheiros,
  Map<String, Uint8List> porEnviar = const {},
  List<RegistoEtapa> locais = const [],
}) {
  bool naEtapa(DateTime data) =>
      !data.isBefore(desde) && (ate == null || data.isBefore(ate));

  final fotografias = {
    for (final ficheiro in ficheiros)
      if (ficheiro.eFotografia) ficheiro.nome: ficheiro,
  };
  final comNota = <String>{};
  final registos = <RegistoEtapa>[];
  for (final nota in notas) {
    final registo = RegistoEtapa.daNota(
      nota,
      fotografias: fotografias,
      porEnviar: porEnviar,
    );
    if (registo.nomeFotografia != null) comNota.add(registo.nomeFotografia!);
    final daEtapa = nota.etapaTrabalhoId == null
        ? naEtapa(registo.data)
        : nota.etapaTrabalhoId == etapaId;
    if (daEtapa) registos.add(registo);
  }
  for (final fotografia in fotografias.values) {
    if (!comNota.contains(fotografia.nome) &&
        naEtapa(fotografia.dataCarregamento)) {
      registos.add(
        RegistoEtapa(
          data: fotografia.dataCarregamento,
          autor: fotografia.carregadoPor,
          fotografia: fotografia,
        ),
      );
    }
  }
  registos.addAll(locais.where((registo) => naEtapa(registo.data)));
  registos.sort((a, b) => a.data.compareTo(b.data));
  return registos;
}
