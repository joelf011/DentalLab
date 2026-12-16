import 'dart:typed_data';

import 'package:app_mobile/colaborador/dados/ficheiro_trabalho.dart';
import 'package:app_mobile/colaborador/dados/fotos_pendentes.dart';
import 'package:app_mobile/colaborador/dados/nota_trabalho.dart';
import 'package:app_mobile/comum/anexos.dart';

// A nota que acompanha uma fotografia: a descrição escrita pelo colaborador e,
// na última linha, "Anexo: <nome da fotografia>", como as notas do site.
// A etapa não vai no texto: vai na nota (etapa_trabalho_id).
// Ex.: "Bolha junto ao 15.\nAnexo: foto_1765280000000.jpg"
String notaDaFotografia(String descricao, String nomeFotografia) {
  return '$descricao\n$marcaAnexo$nomeFotografia';
}

// Uma fotografia de um registo: a que está na API (descarrega-se) ou a que
// ainda está no telemóvel, por enviar. Pode não haver nenhuma das duas (ex.:
// anexada no site, mas ainda não carregada na lista de ficheiros).
class FotografiaRegisto {
  const FotografiaRegisto({required this.nome, this.ficheiro, this.bytes});

  final String nome;
  final FicheiroTrabalho? ficheiro;
  final Uint8List? bytes;
}

// O que ficou registado numa etapa: uma nota (com as fotografias e os outros
// ficheiros anexados) ou uma fotografia solta, sem nota.
class RegistoEtapa {
  const RegistoEtapa({
    required this.data,
    required this.autor,
    this.texto,
    this.etapaTrabalhoId,
    this.fotografias = const [],
    this.outrosAnexos = const [],
    this.porEnviar = false,
  });

  // Uma nota: o texto sem as linhas "Anexo:" e, de cada anexo, a fotografia
  // (a que está na API, pelo nome, ou a que ainda está no telemóvel) ou o nome
  // do ficheiro, se não for uma fotografia.
  factory RegistoEtapa.daNota(
    NotaTrabalho nota, {
    Map<String, FicheiroTrabalho> ficheiros = const {},
    Map<String, Uint8List> bytes = const {},
    bool porEnviar = false,
  }) {
    final partes = partirNota(nota.conteudo);
    return RegistoEtapa(
      data: nota.dataCriacao,
      autor: nota.autor,
      texto: partes.corpo.isEmpty ? null : partes.corpo,
      etapaTrabalhoId: nota.etapaTrabalhoId,
      fotografias: [
        for (final nome in partes.anexos)
          if (eFotografia(nome))
            FotografiaRegisto(
              nome: nome,
              ficheiro: ficheiros[nome],
              bytes: bytes[nome],
            ),
      ],
      outrosAnexos: [
        for (final nome in partes.anexos)
          if (!eFotografia(nome)) nome,
      ],
      porEnviar: porEnviar,
    );
  }

  final DateTime data;
  final String autor;
  final String? texto; // a nota, ou a descrição da fotografia
  final int? etapaTrabalhoId; // a etapa a que a nota está ligada
  final List<FotografiaRegisto> fotografias;
  final List<String> outrosAnexos; // STL, PDF...: abrem-se no site
  final bool porEnviar; // a nota ainda está no telemóvel

  bool get temFotografia => fotografias.isNotEmpty;
}

// As fotografias ainda no telemóvel (FotosPendentes): enquanto estão na fila,
// a nota ainda não foi aceite pela API. Aparecem logo, com a imagem guardada
// no telemóvel e a etapa em que foram tiradas.
List<RegistoEtapa> registosPorEnviar(
  List<FotoPendente> fotos,
  Map<String, Uint8List> bytes, {
  required String autor,
}) {
  return [
    for (final foto in fotos)
      RegistoEtapa.daNota(
        NotaTrabalho(
          id: foto.id,
          autor: autor,
          // Sem nota (guardada antes de a nota ser obrigatória): só a fotografia
          conteudo: foto.nota ?? '$marcaAnexo${foto.nome}',
          dataCriacao: foto.criadoEm,
          etapaTrabalhoId: foto.etapaTrabalhoId,
        ),
        bytes: bytes,
        porEnviar: true,
      ),
  ];
}

// Os registos de uma etapa, do mais antigo para o mais recente.
// As notas ligadas a uma etapa (etapa_trabalho_id: a nota de transição e as
// notas das fotografias) contam só nessa etapa. As outras, e as fotografias
// soltas, contam pela data: desde que a etapa começou [desde] até a seguinte
// começar [ate] (sem fim, se ate for null).
// notas e ficheiros: os do trabalho, vindos da API.
// bytes: as fotografias deste trabalho ainda no telemóvel, pelo nome.
// locais: os registos ainda por enviar (registosPorEnviar).
List<RegistoEtapa> registosEntre(
  DateTime desde,
  DateTime? ate, {
  required int etapaId,
  required List<NotaTrabalho> notas,
  required List<FicheiroTrabalho> ficheiros,
  Map<String, Uint8List> bytes = const {},
  List<RegistoEtapa> locais = const [],
}) {
  bool daEtapa(RegistoEtapa registo) {
    final etapa = registo.etapaTrabalhoId;
    if (etapa != null) return etapa == etapaId;
    return !registo.data.isBefore(desde) &&
        (ate == null || registo.data.isBefore(ate));
  }

  // Pelo nome; se houver vários com o mesmo nome, fica o mais recente.
  final porNome = {
    for (final ficheiro in ficheiros)
      if (ficheiro.eFotografia) ficheiro.nome: ficheiro,
  };
  final registos = [
    for (final nota in notas)
      RegistoEtapa.daNota(nota, ficheiros: porNome, bytes: bytes),
    ...locais,
  ];
  // Uma fotografia anexada a uma nota (ou por anexar, na fila) aparece com
  // ela; as outras aparecem sozinhas, como fotografias sem nota.
  final comNota = {
    for (final registo in registos)
      for (final fotografia in registo.fotografias) fotografia.nome,
  };
  for (final ficheiro in porNome.values) {
    if (ficheiro.comentarioId == null && !comNota.contains(ficheiro.nome)) {
      registos.add(
        RegistoEtapa(
          data: ficheiro.dataCarregamento,
          autor: ficheiro.carregadoPor,
          fotografias: [
            FotografiaRegisto(
              nome: ficheiro.nome,
              ficheiro: ficheiro,
              bytes: bytes[ficheiro.nome],
            ),
          ],
        ),
      );
    }
  }
  return registos.where(daEtapa).toList()
    ..sort((a, b) => a.data.compareTo(b.data));
}
