import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/colaborador/dados/servidor_colaborador.dart';
import 'package:app_mobile/comum/ficheiro.dart';
import 'package:app_mobile/configuracao.dart';

// Uma fotografia guardada no telemóvel, à espera de ser enviada para a API.
class FotoPendente {
  const FotoPendente({
    required this.id,
    required this.trabalhoId,
    required this.caminhoLocal,
    required this.nome,
    required this.criadoEm,
    this.nota,
    this.notaEnviada = false,
  });

  factory FotoPendente.deLinha(Map<String, Object?> linha) {
    return FotoPendente(
      id: linha['id'] as int,
      trabalhoId: linha['trabalho_id'] as int,
      caminhoLocal: linha['caminho_local'] as String,
      nome: linha['nome'] as String,
      criadoEm: DateTime.parse(linha['criado_em'] as String),
      nota: linha['nota'] as String?,
      notaEnviada: linha['nota_enviada'] == 1,
    );
  }

  final int id;
  final int trabalhoId;
  final String caminhoLocal; // onde o Ficheiro a guardou
  final String nome; // o nome com que vai para a API
  final DateTime criadoEm;
  // A nota que vai com a fotografia (notaDaFotografia): é enviada primeiro.
  final String? nota;
  final bool notaEnviada;
}

// Envia as fotografias da lista, uma a uma. A que a API aceitar sai da fila;
// a que falhar (ex.: sem rede) fica para a próxima vez, e passa-se à seguinte.
// Devolve quantas foram enviadas.
Future<int> enviarFila(
  List<FotoPendente> fotos, {
  required Future<void> Function(FotoPendente foto) enviar,
  required Future<void> Function(FotoPendente foto) remover,
}) async {
  var enviadas = 0;
  for (final foto in fotos) {
    try {
      await enviar(foto);
    } catch (_) {
      continue; // fica na fila
    }
    await remover(foto);
    enviadas++;
  }
  return enviadas;
}

// Fila das fotografias do colaborador por enviar: a tabela fotos_pendentes
// (SQFLite, num ficheiro só dela) e as imagens na pasta de documentos da app.
// Cada fotografia leva a sua nota (a descrição), que é enviada antes dela.
// Estar na tabela é estar "por enviar". A fila envia-se ao guardar uma
// fotografia e sempre que a vista do colaborador abre ou volta a aparecer.
// Só existe em Android, iOS e macOS. Na web e no Windows, e com os dados de
// demonstração, a fotografia é enviada diretamente (sem fila).
class FotosPendentes {
  static Database? _bd;
  // Um envio de cada vez: um pedido novo espera que o anterior acabe.
  static Future<void> _envio = Future<void>.value();

  static bool get disponivel =>
      !kIsWeb &&
      !usarDadosDemo &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  static Future<Database> _abrir() async {
    _bd ??= await openDatabase(
      '${await getDatabasesPath()}/fotos_pendentes.db',
      version: 2,
      onCreate: _criarTabela,
      onUpgrade: _atualizarTabela,
    );
    return _bd!;
  }

  static Future<void> _criarTabela(Database bd, int versao) {
    return bd.execute(
      'CREATE TABLE fotos_pendentes ('
      'id INTEGER PRIMARY KEY AUTOINCREMENT, '
      'trabalho_id INTEGER NOT NULL, '
      'caminho_local TEXT NOT NULL, '
      'nome TEXT NOT NULL, '
      'criado_em TEXT NOT NULL, '
      'nota TEXT, '
      'nota_enviada INTEGER NOT NULL DEFAULT 0)',
    );
  }

  // Versão 2: cada fotografia passa a levar a sua nota.
  static Future<void> _atualizarTabela(
    Database bd,
    int versaoAntiga,
    int versaoNova,
  ) async {
    if (versaoAntiga < 2) {
      await bd.execute('ALTER TABLE fotos_pendentes ADD COLUMN nota TEXT');
      await bd.execute(
        'ALTER TABLE fotos_pendentes '
        'ADD COLUMN nota_enviada INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  // Guarda a fotografia no telemóvel e põe-na na fila, com a sua nota.
  // Devolve o id da linha.
  static Future<int> guardar({
    required int trabalhoId,
    required String nome,
    required Uint8List bytes,
    String? nota,
  }) async {
    final ficheiro = await const Ficheiro().guardar(
      bytes,
      nome,
      persistente: true,
    );
    final bd = await _abrir();
    return bd.rawInsert(
      'INSERT INTO fotos_pendentes '
      '(trabalho_id, caminho_local, nome, criado_em, nota) '
      'VALUES (?, ?, ?, ?, ?)',
      [trabalhoId, ficheiro.path, nome, DateTime.now().toIso8601String(), nota],
    );
  }

  // A nota já chegou à API: se a fotografia falhar, não se envia outra vez.
  static Future<void> marcarNotaEnviada(FotoPendente foto) async {
    final bd = await _abrir();
    await bd.update(
      'fotos_pendentes',
      {'nota_enviada': 1},
      where: 'id = ?',
      whereArgs: [foto.id],
    );
  }

  // As fotografias por enviar (todas, ou só as de um trabalho), pela ordem.
  static Future<List<FotoPendente>> obter({int? trabalhoId}) async {
    final bd = await _abrir();
    final linhas = await bd.query(
      'fotos_pendentes',
      where: trabalhoId == null ? null : 'trabalho_id = ?',
      whereArgs: trabalhoId == null ? null : [trabalhoId],
      orderBy: 'id',
    );
    return linhas.map(FotoPendente.deLinha).toList();
  }

  static Future<bool> existe(int id) async {
    final bd = await _abrir();
    final linhas = await bd.query(
      'fotos_pendentes',
      where: 'id = ?',
      whereArgs: [id],
    );
    return linhas.isNotEmpty;
  }

  // Tira da fila (a API já a aceitou) e apaga a imagem guardada no telemóvel.
  static Future<void> remover(FotoPendente foto) async {
    final bd = await _abrir();
    await bd.delete('fotos_pendentes', where: 'id = ?', whereArgs: [foto.id]);
    await const Ficheiro().apagar(foto.caminhoLocal);
  }

  // Envia a fila toda: POST /trabalhos/:id/ficheiros?tipo=Fotografia.
  // Não lança erros: o que não for enviado fica na fila.
  static Future<void> enviar() {
    _envio = _envio.then((_) => _enviarTudo());
    return _envio;
  }

  static Future<void> _enviarTudo() async {
    if (!disponivel || Sessao.atual == null) return;
    try {
      const servidor = ServidorColaborador();
      await enviarFila(
        await obter(),
        enviar: (foto) async {
          if (foto.nota != null && !foto.notaEnviada) {
            await servidor.adicionarNota(foto.trabalhoId, foto.nota!);
            await marcarNotaEnviada(foto);
          }
          final bytes = await const Ficheiro().ler(foto.caminhoLocal);
          await servidor.adicionarFotografia(foto.trabalhoId, foto.nome, bytes);
        },
        remover: remover,
      );
    } catch (_) {
      // Sem acesso à base de dados do telemóvel: tenta-se na próxima vez.
    }
  }
}
