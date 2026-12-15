import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:app_mobile/app_go_router.dart';
import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/autenticacao/dados/sessao_guardada.dart';
import 'package:app_mobile/configuracao.dart';

// Pedidos à API (Aula 8: package http + jsonDecode).
// Cada função põe o token de quem tem sessão e devolve os dados da resposta
// já descodificados (um Map, uma List, ou null quando a API não devolve nada).
// Se a API responder com erro, lança uma Exception com a mensagem da API,
// pronta a mostrar ao utilizador.
//
// Exemplo: final lista = await pedidoGet('/tipos-trabalho') as List;
// A documentação das rotas está em <urlApi>/docs (com a API a correr).

Future<dynamic> pedidoGet(String caminho) {
  return _enviar(
    () => http.get(Uri.parse('$urlApi$caminho'), headers: _cabecalhos()),
  );
}

Future<dynamic> pedidoPost(String caminho, [Object? dados]) {
  // Sem dados (ex.: POST /notificacoes/lidas), não se diz que vai JSON:
  // a API recusa um pedido "JSON" sem corpo.
  return _enviar(
    () => http.post(
      Uri.parse('$urlApi$caminho'),
      headers: _cabecalhos(json: dados != null),
      body: dados == null ? null : jsonEncode(dados),
    ),
  );
}

Future<dynamic> pedidoPut(String caminho, Object dados) {
  return _enviar(
    () => http.put(
      Uri.parse('$urlApi$caminho'),
      headers: _cabecalhos(),
      body: jsonEncode(dados),
    ),
  );
}

Future<dynamic> pedidoPatch(String caminho, Object dados) {
  return _enviar(
    () => http.patch(
      Uri.parse('$urlApi$caminho'),
      headers: _cabecalhos(),
      body: jsonEncode(dados),
    ),
  );
}

Future<dynamic> pedidoDelete(String caminho) {
  return _enviar(
    () => http.delete(Uri.parse('$urlApi$caminho'), headers: _cabecalhos()),
  );
}

// Envia um ficheiro (um de cada vez, até 50 MB). Vai em bytes, para
// funcionar também na web (onde não há caminho de ficheiro).
// caminho: '/ordens/1/ficheiros' ou '/trabalhos/1/ficheiros'
// tipo: 'STL', 'Fotografia', 'Documento' ou 'Outro'
Future<dynamic> enviarFicheiro(
  String caminho,
  String tipo,
  String nome,
  Uint8List bytes,
) {
  return _enviar(() async {
    final pedido = http.MultipartRequest(
      'POST',
      Uri.parse('$urlApi$caminho?tipo=${Uri.encodeQueryComponent(tipo)}'),
    );
    pedido.headers.addAll(_cabecalhos(json: false));
    pedido.files.add(
      http.MultipartFile.fromBytes('ficheiro', bytes, filename: nome),
    );
    return http.Response.fromStream(await pedido.send());
  });
}

// Descarrega um ficheiro (ex.: '/ficheiros/12') e devolve os bytes, para mostrar
// uma fotografia na app. Os outros ficheiros abrem-se no site.
Future<Uint8List> descarregarBytes(String caminho) async {
  final http.Response resposta;
  try {
    resposta = await http.get(
      Uri.parse('$urlApi$caminho'),
      headers: _cabecalhos(json: false),
    );
  } on http.ClientException {
    throw Exception('Não foi possível ligar ao servidor. Tente novamente.');
  }
  // Com erro, lerResposta lança a Exception com a mensagem da API
  if (resposta.statusCode >= 400) lerResposta(resposta);
  return resposta.bodyBytes;
}

// Lê a resposta da API: devolve os dados, ou lança uma Exception com a
// mensagem da API. Também é usada pelo ServidorAutenticacao.
dynamic lerResposta(http.Response resposta) {
  // 401 com sessão: o token já não serve (expirou). Apaga a sessão e volta ao login.
  if (resposta.statusCode == 401 && Sessao.atual != null) {
    Sessao.atual = null;
    SessaoGuardada.apagar();
    rotas.go(Rotas.login);
    throw Exception('A sessão terminou. Inicie sessão novamente.');
  }
  if (resposta.body.isEmpty) {
    if (resposta.statusCode >= 400) {
      throw Exception('Ocorreu um erro. Tente novamente.');
    }
    return null; // 204: correu bem e não há dados
  }
  final dados = jsonDecode(utf8.decode(resposta.bodyBytes));
  if (resposta.statusCode >= 400) {
    throw Exception(dados['mensagem'] ?? 'Ocorreu um erro. Tente novamente.');
  }
  return dados;
}

// Faz o pedido e trata a falta de ligação (API desligada, sem rede, IP errado).
Future<dynamic> _enviar(Future<http.Response> Function() fazerPedido) async {
  final http.Response resposta;
  try {
    resposta = await fazerPedido();
  } on http.ClientException {
    throw Exception('Não foi possível ligar ao servidor. Tente novamente.');
  }
  return lerResposta(resposta);
}

// Cabeçalhos de todos os pedidos: o token de quem tem sessão e o tipo dos dados.
Map<String, String> _cabecalhos({bool json = true}) {
  final token = Sessao.atual?.token;
  return {
    if (json) 'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };
}
