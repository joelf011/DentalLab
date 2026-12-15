import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'package:app_mobile/cliente/dados/encomenda_nova.dart';
import 'package:app_mobile/cliente/nova_encomenda/rascunho_trabalho.dart';

// A Nova encomenda a meio, guardada no telemóvel enquanto a câmara, a galeria
// ou os ficheiros do telemóvel estão abertos por cima da app.
//
// Em telemóveis com pouca memória, o Android pode fechar a app nesse momento.
// Ao voltar, a app arranca de novo e abre a vista da clínica, que reabre a
// encomenda como estava. A fotografia tirada não se perde: o image_picker
// guarda-a para a app a ir buscar (retrieveLostData).
//
// Só em Android: é onde a app pode ser fechada assim e onde existe o
// retrieveLostData. Fica numa pasta da app: o JSON e cada anexo num ficheiro.
class RascunhoEncomenda {
  RascunhoEncomenda({
    required this.clinicaId,
    required this.natureza,
    required this.medico,
    required this.identificacao,
    required this.idade,
    required this.sexo,
    required this.proximaConsulta,
    required this.passo,
    required this.trabalhos,
    required this.trabalhoAberto,
  });

  // [bytes]: o conteúdo de cada anexo, pelo nome do ficheiro onde foi gravado.
  factory RascunhoEncomenda.deJson(
    Map<String, dynamic> json,
    Map<String, Uint8List> bytes,
  ) {
    Map<String, Anexo> anexos(List<dynamic> lista) => {
      for (final anexo in lista.cast<Map<String, dynamic>>())
        anexo['chave'] as String: Anexo(
          anexo['nome'] as String,
          bytes[anexo['ficheiro']]!,
        ),
    };
    final consulta = json['proxima_consulta'] as String?;
    return RascunhoEncomenda(
      clinicaId: json['clinica_id'] as int,
      natureza: json['natureza'] as String?,
      medico: json['medico'] as String,
      identificacao: json['identificacao'] as String,
      idade: json['idade'] as String,
      sexo: json['sexo'] as String?,
      proximaConsulta: consulta == null ? null : DateTime.parse(consulta),
      passo: json['passo'] as int,
      trabalhoAberto: json['trabalho_aberto'] as int,
      trabalhos: [
        for (final trabalho
            in (json['trabalhos'] as List).cast<Map<String, dynamic>>())
          RascunhoTrabalho()
            ..tipo = trabalho['tipo'] == null
                ? null
                : TipoTrabalho.deJson(trabalho['tipo'])
            ..cor = trabalho['cor'] as String
            ..descricao = trabalho['descricao'] as String
            ..dentes = List<int>.from(trabalho['dentes'] as List)
            ..ficheiros.addAll(anexos(trabalho['ficheiros'] as List))
            ..fotografias.addAll(anexos(trabalho['fotografias'] as List)),
      ],
    );
  }

  final int clinicaId; // só reabre com a sessão da mesma clínica
  final String? natureza;
  final String medico;
  final String identificacao;
  final String idade;
  final String? sexo;
  final DateTime? proximaConsulta;
  final int passo; // 1 ou 2
  final List<RascunhoTrabalho> trabalhos;
  final int trabalhoAberto; // o trabalho que abriu a câmara ou a galeria

  static bool get disponivel => !kIsWeb && Platform.isAndroid;

  static const _nomeJson = 'rascunho.json';

  // Os anexos de todos os trabalhos, pela ordem em que aparecem no JSON:
  // por trabalho, primeiro os ficheiros e depois as fotografias.
  List<Anexo> get _anexos => [
    for (final trabalho in trabalhos) ...[
      ...trabalho.ficheiros.values,
      ...trabalho.fotografias.values,
    ],
  ];

  // Nome do ficheiro de cada anexo (anexo_0, anexo_1, ...) e o seu conteúdo.
  Map<String, Uint8List> get bytesDosAnexos => {
    for (final (numero, anexo) in _anexos.indexed) 'anexo_$numero': anexo.bytes,
  };

  // Tudo menos o conteúdo dos anexos, que vai à parte (bytesDosAnexos).
  Map<String, dynamic> paraJson() {
    var numero = 0;
    List<Map<String, String>> anexos(Map<String, Anexo> lista) => [
      for (final MapEntry(key: chave, value: anexo) in lista.entries)
        {'chave': chave, 'nome': anexo.nome, 'ficheiro': 'anexo_${numero++}'},
    ];
    return {
      'clinica_id': clinicaId,
      'natureza': natureza,
      'medico': medico,
      'identificacao': identificacao,
      'idade': idade,
      'sexo': sexo,
      'proxima_consulta': proximaConsulta?.toIso8601String(),
      'passo': passo,
      'trabalho_aberto': trabalhoAberto,
      'trabalhos': [
        for (final trabalho in trabalhos)
          {
            'tipo': trabalho.tipo == null
                ? null
                : {
                    'id': trabalho.tipo!.id,
                    'nome': trabalho.tipo!.nome,
                    'descricao': trabalho.tipo!.descricao,
                  },
            'cor': trabalho.cor,
            'descricao': trabalho.descricao,
            'dentes': trabalho.dentes,
            'ficheiros': anexos(trabalho.ficheiros),
            'fotografias': anexos(trabalho.fotografias),
          },
      ],
    };
  }

  static Future<Directory> _pasta() async {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}/rascunho_encomenda');
  }

  // Grava por cima do rascunho anterior. Se falhar, a câmara abre na mesma.
  Future<void> guardar() async {
    if (!disponivel) return;
    try {
      final pasta = await _pasta();
      if (await pasta.exists()) await pasta.delete(recursive: true);
      await pasta.create(recursive: true);
      for (final MapEntry(key: nome, value: bytes) in bytesDosAnexos.entries) {
        await File('${pasta.path}/$nome').writeAsBytes(bytes, flush: true);
      }
      // O JSON fica para o fim: sem ele, um rascunho gravado a meio não conta.
      await File(
        '${pasta.path}/$_nomeJson',
      ).writeAsString(jsonEncode(paraJson()), flush: true);
    } catch (_) {
      await apagar();
    }
  }

  static Future<void> apagar() async {
    if (!disponivel) return;
    try {
      final pasta = await _pasta();
      if (await pasta.exists()) await pasta.delete(recursive: true);
    } catch (_) {
      // Fica para a próxima vez que for gravado ou apagado.
    }
  }

  // Tira do telemóvel o rascunho guardado e devolve-o, se for desta clínica.
  static Future<RascunhoEncomenda?> retomar({required int clinicaId}) async {
    if (!disponivel) return null;
    try {
      final pasta = await _pasta();
      final ficheiro = File('${pasta.path}/$_nomeJson');
      if (!await ficheiro.exists()) return null;
      final json =
          jsonDecode(await ficheiro.readAsString()) as Map<String, dynamic>;
      if (json['clinica_id'] != clinicaId) return null;
      final bytes = <String, Uint8List>{};
      for (final trabalho in json['trabalhos'] as List) {
        for (final anexo in [
          ...trabalho['ficheiros'] as List,
          ...trabalho['fotografias'] as List,
        ]) {
          final nome = anexo['ficheiro'] as String;
          bytes[nome] = await File('${pasta.path}/$nome').readAsBytes();
        }
      }
      return RascunhoEncomenda.deJson(json, bytes);
    } catch (_) {
      return null;
    } finally {
      await apagar();
    }
  }

  // As fotografias que a câmara (ou a galeria) entregou depois de o Android
  // fechar a app. O image_picker só as entrega uma vez.
  static Future<Map<String, Anexo>> fotografiasPerdidas() async {
    if (!disponivel) return {};
    try {
      final resposta = await ImagePicker().retrieveLostData();
      final fotografias = <String, Anexo>{};
      for (final (indice, foto) in (resposta.files ?? <XFile>[]).indexed) {
        // Nome único, como o das fotografias tiradas na hora
        final extensao = foto.name.split('.').last.toLowerCase();
        final nome =
            'foto_${DateTime.now().millisecondsSinceEpoch}_$indice.$extensao';
        final bytes = await foto.readAsBytes();
        if (validarAnexo(nome, bytes.length) != null) continue;
        fotografias[foto.path] = Anexo(nome, bytes);
      }
      return fotografias;
    } catch (_) {
      return {};
    }
  }
}
