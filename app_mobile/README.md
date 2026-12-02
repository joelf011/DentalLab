# app_mobile

App mobile (Flutter) do Laboratório Catarina Domingos: vista da clínica e vista do colaborador
(o Administrador entra na vista do colaborador).

```bash
flutter pub get
flutter run
flutter test      # os testes usam os dados de demonstração
flutter analyze
```

## Ligar à API

- O endereço da API está no `urlApi` de `lib/configuracao.dart`.
- Com `usarDadosDemo = true`, a app usa os dados de demonstração das pastas `dados/` e não precisa da API.
- Como pôr a API a correr: [backend/README.md](../backend/README.md).

## Organização

| Pasta | O que tem |
| --- | --- |
| `lib/autenticacao/` | Login, registo de clínica, conta por aprovar e a sessão |
| `lib/cliente/` | Vista da clínica: Início, Pedidos, Nova encomenda, Alertas, Conta |
| `lib/colaborador/` | Vista do colaborador: Início, Disponíveis, Os Meus, Prazos, detalhe do trabalho, Perfil |
| `lib/comum/` | Peças usadas pelas duas vistas: pedidos à API, tema, widgets, datas e validações |
| `*/dados/` | Modelos, dados de demonstração e as classes `Servidor*`, que fazem os pedidos |

## Regras de código (UC Aplicações para Dispositivos Móveis)

- Nomes em português. Ficheiros com o tipo à frente: `pagina_`, `widget_`, `janela_`, `ecra_`.
- Cada ação tem o seu método (`_entrar`, `_selecionarDestino`...), em vez de código solto no `onPressed`.
- Navegação com `go_router`: todas as rotas na `final rotas` de `app_go_router.dart`.
  A barra de baixo é uma `NavigationBar` com `_indiceAtual` e `_selecionarDestino`.
- Os dados vêm sempre de uma classe `Servidor*`: o `Future` cria-se no `initState` e mostra-se com um `FutureBuilder`
  (a carregar, erro e dados).
- Pedidos à API com o package `http` e `jsonDecode`. Cada modelo tem um `factory X.deJson(...)`.
- `TextEditingController` criados no `initState` e libertados no `dispose`.
- Cores só da `CoresApp` (`lib/comum/tema/cores_app.dart`).
