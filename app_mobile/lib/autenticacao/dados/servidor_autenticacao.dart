import 'package:http/http.dart' as http;

import 'package:app_mobile/autenticacao/dados/sessao.dart';
import 'package:app_mobile/autenticacao/dados/sessao_guardada.dart';
import 'package:app_mobile/cliente/dados/clinica.dart';
import 'package:app_mobile/cliente/dados/dados_demo_cliente.dart';
import 'package:app_mobile/comum/api.dart';
import 'package:app_mobile/configuracao.dart';

// Pedidos de autenticação: login, sessão guardada, registo de clínica e palavra-passe.
// O url da API vem no construtor e cada pedido é uma tarefa assíncrona.
class ServidorAutenticacao {
  const ServidorAutenticacao({this.url = urlApi});

  final String url;

  // Devolve a sessão, ou null se o e-mail ou a palavra-passe estiverem errados
  // (só nos dados de demonstração). Com a API, os erros (palavra-passe errada,
  // conta por aprovar, sem ligação...) lançam uma Exception com a mensagem a mostrar.
  Future<Sessao?> entrar(String identificador, String palavraPasse) async {
    if (usarDadosDemo) return _entrarDemo(identificador, palavraPasse);

    // POST /tokens: {"token": "...", "utilizador": {"id", "nome", "cargo", "cliente_id", "email", "password_temporaria"}}
    final resposta = await pedidoPost('/tokens', {
      'email': identificador.trim(),
      'password': palavraPasse,
    });
    final token = resposta['token'] as String;
    final sessao = await _criarSessao(resposta['utilizador'], token);
    await SessaoGuardada.guardar(token);
    return sessao;
  }

  // Ao abrir a app: se houver um token guardado e ainda servir (GET /sessao),
  // devolve a sessão sem pedir o login. Senão, devolve null.
  Future<Sessao?> retomarSessao() async {
    final token = await SessaoGuardada.ler();
    if (token == null) return null;
    try {
      final utilizador = await _pedirComToken('/sessao', token);
      return await _criarSessao(utilizador, token);
    } on Exception {
      // O token expirou (401) ou não há ligação: pede-se o login.
      await SessaoGuardada.apagar();
      return null;
    }
  }

  // Termina a sessão: esquece quem entrou e apaga o token guardado.
  Future<void> terminarSessao() async {
    Sessao.atual = null;
    await SessaoGuardada.apagar();
  }

  // Regista uma clínica. A conta fica a aguardar validação do laboratório.
  // Em caso de erro lança uma Exception com a mensagem a mostrar.
  Future<void> registarClinica({
    required String nome,
    required String nif,
    required String morada,
    required String telefone,
    required String email,
    required String palavraPasse,
  }) async {
    if (usarDadosDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      return;
    }
    // POST /registos
    await pedidoPost('/registos', {
      'nome': nome.trim(),
      'nif': nif.trim(),
      'morada_faturacao': morada.trim(),
      'telefone': telefone.trim(),
      'email': email.trim(),
      'password': palavraPasse,
    });
  }

  // Altera a palavra-passe de quem tem sessão.
  // Em caso de erro (palavra-passe atual errada, ...) lança uma Exception
  // com a mensagem a mostrar.
  Future<void> alterarPalavraPasse(String atual, String nova) async {
    if (usarDadosDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      return;
    }
    // PUT /conta/palavra-passe
    await pedidoPut('/conta/palavra-passe', {
      'password_atual': atual,
      'password_nova': nova,
    });
  }

  // Cria a sessão a partir de quem entrou. Numa clínica, vai também buscar
  // os dados da clínica (GET /clientes/:id), para mostrar o nome dela.
  Future<Sessao> _criarSessao(
    Map<String, dynamic> utilizador,
    String token,
  ) async {
    final cargo = utilizador['cargo'] as String;
    final eCliente = cargo == 'Cliente';
    Clinica? clinica;
    if (eCliente) {
      final dados = await _pedirComToken(
        '/clientes/${utilizador['cliente_id']}',
        token,
      );
      clinica = Clinica.deJson(dados);
    }
    return Sessao(
      id: utilizador['id'] as int,
      nome: utilizador['nome'] as String,
      email: utilizador['email'] as String,
      cargo: cargo,
      // Colaborador e Administrador entram os dois na vista do colaborador.
      perfil: eCliente ? Perfil.cliente : Perfil.colaborador,
      clinica: clinica,
      token: token,
      passwordTemporaria: utilizador['password_temporaria'] as bool,
    );
  }

  // GET com um token que ainda não está na sessão (antes de entrar).
  Future<dynamic> _pedirComToken(String caminho, String token) async {
    final http.Response resposta;
    try {
      resposta = await http.get(
        Uri.parse('$url$caminho'),
        headers: {'Authorization': 'Bearer $token'},
      );
    } on http.ClientException {
      throw Exception('Não foi possível ligar ao servidor. Tente novamente.');
    }
    return lerResposta(resposta);
  }

  // Contas de demonstração:
  //   clinica / 123 (ou e-mail da clínica / clinica)
  //   colaborador / 123
  //   catarina@lcd.pt / admin (administrador)
  Future<Sessao?> _entrarDemo(String identificador, String palavraPasse) async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    final login = identificador.trim().toLowerCase();

    for (final clinica in clinicasDemo) {
      final atalho = login == 'clinica' && palavraPasse == '123';
      final completo = login == clinica.email && palavraPasse == 'clinica';
      if (atalho || completo) {
        return Sessao(
          id: 100 + clinica.id,
          nome: clinica.nome,
          email: clinica.email ?? login,
          cargo: 'Cliente',
          perfil: Perfil.cliente,
          clinica: clinica,
        );
      }
    }

    if (login == 'colaborador' && palavraPasse == '123') {
      return const Sessao(
        id: 2,
        nome: 'Ana Martins',
        email: 'ana@lcd.pt',
        cargo: 'Colaborador',
        perfil: Perfil.colaborador,
      );
    }

    if (login == 'catarina@lcd.pt' && palavraPasse == 'admin') {
      return const Sessao(
        id: 1,
        nome: 'Catarina Domingos',
        email: 'catarina@lcd.pt',
        cargo: 'Administrador',
        perfil: Perfil.colaborador,
      );
    }

    return null;
  }
}
