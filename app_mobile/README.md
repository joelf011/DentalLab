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

A app usa por omissão a API publicada. O endereço pode ser alterado com `--dart-define=URL_API=...`. Os testes usam demonstração automaticamente. Para testar os formulários com dados de demonstração, usa `flutter run --dart-define=DEMO=true`.

```powershell
flutter run --dart-define=DEMO=false
flutter test
# Backend local, num navegador no mesmo PC
flutter run -d chrome --dart-define=DEMO=false --dart-define=URL_API=http://localhost:3000/api/v1
```

O envio cria a ordem com `POST /ordens` e associa os anexos a `/ordens/:id/ficheiros`. Se um anexo falhar, mantém o formulário aberto e usa **Reenviar anexos pendentes** para continuar a mesma encomenda.

## Gerar e instalar o APK

Para esta configuração de Gradle, usa o JDK 17. O APK de distribuição interna usa a chave de depuração configurada no projeto.

```powershell
flutter build apk --release --dart-define=DEMO=false --dart-define=URL_API=https://dentallab-3ldt.onrender.com/api/v1
adb devices
adb -s SERIAL install -r build/app/outputs/flutter-apk/app-release.apk
```

Substitui `SERIAL` pelo identificador devolvido por `adb devices`.

No primeiro telemóvel, entra como clínica e cria uma encomenda de teste com dois trabalhos, dentes e anexos. Confirma nos Pedidos o ID devolvido e no backend os ficheiros dessa ordem. Se um anexo falhar, mantém o formulário aberto e usa **Reenviar anexos pendentes**. No segundo telemóvel, entra como colaborador e verifica a sessão e a vista do laboratório.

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
