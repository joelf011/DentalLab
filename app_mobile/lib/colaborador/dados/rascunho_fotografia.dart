import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

// A janela "Adicionar Fotografia" aberta, guardada no telemóvel enquanto a
// câmara ou a galeria estão por cima da app: de quem é, de que trabalho, se
// foi aberta num cartão de "Os Meus" ou no detalhe do trabalho, e a nota que já
// estava escrita.
//
// Em telemóveis com pouca memória, o Android pode fechar a app nesse momento.
// Ao voltar, a app arranca de novo e abre a vista do colaborador, que volta ao
// mesmo sítio e reabre a janela com a fotografia tirada. A fotografia não se
// perde: o image_picker guarda-a para a app a ir buscar (retrieveLostData).
// Se a app não for fechada, o rascunho é apagado ao voltar e nada muda.
//
// Só em Android, como o RascunhoEncomenda da clínica.
class RascunhoFotografia {
  const RascunhoFotografia({
    required this.utilizadorId,
    required this.trabalhoId,
    required this.emOsMeus,
    this.descricao = '',
  });

  factory RascunhoFotografia.deJson(Map<String, dynamic> json) {
    return RascunhoFotografia(
      utilizadorId: json['utilizador_id'] as int,
      trabalhoId: json['trabalho_id'] as int,
      emOsMeus: json['em_os_meus'] as bool,
      descricao: json['descricao'] as String? ?? '',
    );
  }

  final int utilizadorId; // só reabre com a sessão da mesma pessoa
  final int trabalhoId;
  final bool emOsMeus; // true: cartão de "Os Meus"; false: detalhe
  final String descricao; // a nota da fotografia, se já tinha sido escrita

  static bool get disponivel => !kIsWeb && Platform.isAndroid;

  Map<String, dynamic> paraJson() => {
    'utilizador_id': utilizadorId,
    'trabalho_id': trabalhoId,
    'em_os_meus': emOsMeus,
    'descricao': descricao,
  };

  static Future<File> _ficheiro() async {
    final base = await getApplicationSupportDirectory();
    return File('${base.path}/rascunho_fotografia.json');
  }

  // Antes de abrir a câmara ou a galeria. Se falhar, abrem na mesma.
  Future<void> guardar() async {
    if (!disponivel) return;
    try {
      final ficheiro = await _ficheiro();
      await ficheiro.writeAsString(jsonEncode(paraJson()), flush: true);
    } catch (_) {
      await apagar();
    }
  }

  // Ao voltar da câmara ou da galeria sem a app ter sido fechada.
  static Future<void> apagar() async {
    if (!disponivel) return;
    try {
      final ficheiro = await _ficheiro();
      if (await ficheiro.exists()) await ficheiro.delete();
    } catch (_) {
      // Fica para a próxima vez que for gravado ou apagado.
    }
  }

  // Tira do telemóvel o rascunho guardado e devolve-o, se for desta pessoa.
  static Future<RascunhoFotografia?> retomar({
    required int utilizadorId,
  }) async {
    if (!disponivel) return null;
    try {
      final ficheiro = await _ficheiro();
      if (!await ficheiro.exists()) return null;
      final rascunho = RascunhoFotografia.deJson(
        jsonDecode(await ficheiro.readAsString()) as Map<String, dynamic>,
      );
      return rascunho.utilizadorId == utilizadorId ? rascunho : null;
    } catch (_) {
      return null;
    } finally {
      await apagar();
    }
  }

  // A fotografia que a câmara (ou a galeria) entregou depois de o Android
  // fechar a app (null se não houver). O image_picker só a entrega uma vez.
  static Future<XFile?> fotografiaPerdida() async {
    if (!disponivel) return null;
    try {
      final resposta = await ImagePicker().retrieveLostData();
      return resposta.file;
    } catch (_) {
      return null;
    }
  }
}
