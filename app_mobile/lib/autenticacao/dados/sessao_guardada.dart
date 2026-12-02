import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'package:app_mobile/configuracao.dart';

// Guarda o token da sessão no telemóvel (SQFLite), numa tabela "sessao" com uma
// só linha. Assim, ao abrir a app, não é preciso entrar outra vez (o token dura 7 dias).
// O SQFLite só existe em Android, iOS e macOS (não na web nem no Windows), e com os
// dados de demonstração não há token: nesses casos não se guarda nada, e a sessão
// só dura enquanto a app está aberta.
class SessaoGuardada {
  static Database? _bd;

  static bool get _semBaseDados =>
      kIsWeb ||
      usarDadosDemo ||
      !(defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  static Future<Database> _abrir() async {
    _bd ??= await openDatabase(
      '${await getDatabasesPath()}/dentallab.db',
      version: 1,
      onCreate: _criarTabelas,
    );
    return _bd!;
  }

  static Future<void> _criarTabelas(Database bd, int versao) {
    return bd.execute(
      'CREATE TABLE sessao (id INTEGER PRIMARY KEY, token TEXT NOT NULL)',
    );
  }

  // Guarda o token de quem acabou de entrar (substitui o anterior).
  static Future<void> guardar(String token) async {
    if (_semBaseDados) return;
    try {
      final bd = await _abrir();
      await bd.insert('sessao', {
        'id': 1,
        'token': token,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {
      // Se não for possível guardar, a sessão só dura enquanto a app está aberta.
    }
  }

  // O token guardado, ou null se não houver.
  static Future<String?> ler() async {
    if (_semBaseDados) return null;
    try {
      final bd = await _abrir();
      final linhas = await bd.query('sessao', where: 'id = 1');
      if (linhas.isEmpty) return null;
      return linhas.first['token'] as String;
    } catch (_) {
      return null;
    }
  }

  // Apaga o token (ao terminar sessão, ou quando já não serve).
  static Future<void> apagar() async {
    if (_semBaseDados) return;
    try {
      final bd = await _abrir();
      await bd.delete('sessao');
    } catch (_) {
      // Se não for possível apagar, no próximo arranque o GET /sessao recusa o token.
    }
  }
}
