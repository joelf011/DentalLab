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
    this.etapaTrabalhoId,
    this.ficheiroId,
  });

  factory FotoPendente.deLinha(Map<String, Object?> linha) {
    return FotoPendente(
      id: linha['id'] as int,
      trabalhoId: linha['trabalho_id'] as int,
      caminhoLocal: linha['caminho_local'] as String,
      nome: linha['nome'] as String,
      criadoEm: DateTime.parse(linha['criado_em'] as String),
      nota: linha['nota'] as String?,
      etapaTrabalhoId: linha['etapa_trabalho_id'] as int?,
      ficheiroId: linha['ficheiro_id'] as int?,
    );
  }

  final int id;
  final int trabalhoId;
  final String caminhoLocal; // onde o Ficheiro a guardou
  final String nome; // o nome com que vai para a API
  final DateTime criadoEm;
  // A nota que vai com a fotografia (notaDaFotografia), com a fotografia anexada.
  final String? nota;
  final int? etapaTrabalhoId; // a etapa em que foi tirada
  final int? ficheiroId; // a fotografia já foi enviada: falta a nota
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

// Envia uma fotografia da fila: primeiro a fotografia (o id fica logo guardado
// na linha), depois a nota com esse id e a etapa. Se a nota falhar, da próxima
// vez só se envia a nota, com o id guardado.
// ler: os bytes da fotografia guardada no telemóvel.
Future<void> enviarFotoPendente(
  FotoPendente foto, {
  required ServidorColaborador servidor,
  required Future<Uint8List> Function(FotoPendente foto) ler,
  required Future<void> Function(FotoPendente foto, int ficheiroId)
  guardarFicheiroId,
}) async {
  var ficheiroId = foto.ficheiroId;
  if (ficheiroId != null) {
    // Já foi enviada antes. Se já está anexada a uma nota, a nota chegou (só
    // a resposta se perdeu); se foi apagada entretanto, volta a ser enviada.
    final fotografias = await servidor.obterFotografias(foto.trabalhoId);
    final naApi = fotografias.where((f) => f.id == ficheiroId).firstOrNull;
    if (naApi?.comentarioId != null) return;
    if (naApi == null) ficheiroId = null;
  }
  if (ficheiroId == null) {
    ficheiroId = await servidor.adicionarFotografia(
      foto.trabalhoId,
      foto.nome,
      await ler(foto),
    );
    await guardarFicheiroId(foto, ficheiroId);
  }
  final nota = foto.nota;
  if (nota != null) {
    await servidor.adicionarNota(
      foto.trabalhoId,
      nota,
      ficheiros: [ficheiroId],
      etapaTrabalhoId: foto.etapaTrabalhoId,
    );
  }
}

// Fila das fotografias do colaborador por enviar: a tabela fotos_pendentes
// (SQFLite, num ficheiro só dela) e as imagens na pasta de documentos da app.
// Cada fotografia leva a sua nota (a descrição) e a etapa em que foi tirada.
// Estar na tabela é estar "por enviar": a linha só sai quando a nota é aceite. A fila envia-se ao guardar uma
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
      version: 3,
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
      'etapa_trabalho_id INTEGER, '
      'ficheiro_id INTEGER)',
    );
  }

  // Versão 2: cada fotografia passa a levar a sua nota.
  // Versão 3: a nota leva a fotografia anexada (ficheiro_id) e a etapa.
  static Future<void> _atualizarTabela(
    Database bd,
    int versaoAntiga,
    int versaoNova,
  ) async {
    if (versaoAntiga < 2) {
      await bd.execute('ALTER TABLE fotos_pendentes ADD COLUMN nota TEXT');
    }
    if (versaoAntiga < 3) {
      await bd.execute(
        'ALTER TABLE fotos_pendentes ADD COLUMN etapa_trabalho_id INTEGER',
      );
      await bd.execute(
        'ALTER TABLE fotos_pendentes ADD COLUMN ficheiro_id INTEGER',
      );
    }
    if (versaoAntiga == 2) {
      // Na versão 2 a nota ia antes da fotografia. Se já tinha ido, falta só
      // a fotografia (a coluna nota_enviada deixa de ser usada).
      await bd.update('fotos_pendentes', {
        'nota': null,
      }, where: 'nota_enviada = 1');
    }
  }

  // Guarda a fotografia no telemóvel e põe-na na fila, com a sua nota e a
  // etapa. Devolve o id da linha.
  static Future<int> guardar({
    required int trabalhoId,
    required String nome,
    required Uint8List bytes,
    String? nota,
    int? etapaTrabalhoId,
  }) async {
    final ficheiro = await const Ficheiro().guardar(
      bytes,
      nome,
      persistente: true,
    );
    final bd = await _abrir();
    return bd.rawInsert(
      'INSERT INTO fotos_pendentes '
      '(trabalho_id, caminho_local, nome, criado_em, nota, etapa_trabalho_id) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      [
        trabalhoId,
        ficheiro.path,
        nome,
        DateTime.now().toIso8601String(),
        nota,
        etapaTrabalhoId,
      ],
    );
  }

  // A fotografia já chegou à API: se a nota falhar, não se envia outra vez.
  static Future<void> guardarFicheiroId(
    FotoPendente foto,
    int ficheiroId,
  ) async {
    final bd = await _abrir();
    await bd.update(
      'fotos_pendentes',
      {'ficheiro_id': ficheiroId},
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

  // Envia a fila toda: POST /trabalhos/:id/ficheiros?tipo=Fotografia e
  // POST /trabalhos/:id/notas. Não lança erros: o que não for enviado fica na fila.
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
        enviar: (foto) => enviarFotoPendente(
          foto,
          servidor: servidor,
          ler: (foto) => const Ficheiro().ler(foto.caminhoLocal),
          guardarFicheiroId: guardarFicheiroId,
        ),
        remover: remover,
      );
    } catch (_) {
      // Sem acesso à base de dados do telemóvel: tenta-se na próxima vez.
    }
  }
}
