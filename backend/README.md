# Backend DentalLab

API em **Node.js + Fastify**, ligada ao **PostgreSQL**.

> Quem vai trabalhar no backend (ou a AI que usar) deve ler primeiro o [GUIA_BACKEND.md](GUIA_BACKEND.md): como funciona, regras e receitas.

A lógica da base de dados (tabelas, vistas `vw_*`, funções `fn_*`, procedimentos `pr_*` e triggers) é criada no pgAdmin, a partir dos ficheiros de [`ModelosBaseDeDados/`](../ModelosBaseDeDados/).
A API só faz duas coisas:

- **ler:** `SELECT * FROM vw_...`
- **escrever:** `SELECT fn_..._crud('CREATE' | 'UPDATE' | 'DELETE', ...)` ou `CALL pr_...(...)`

## Arrancar

1. Criar a base de dados `abd_lab_cd` no pgAdmin e correr os ficheiros SQL (ver abaixo).
2. Copiar `.env.example` para `.env` e preencher:
   - `DB_PASSWORD`: a palavra-passe do PostgreSQL;
   - `JWT_SEGREDO`: um texto longo e aleatório (o `.env.example` tem o comando para o gerar);
   - `CORS_ORIGENS`: os endereços dos sites React (já vem preenchido para o Vite);
   - `BREVO_CHAVE_API` ou `SMTP_*` (opcional): como enviar os emails da recuperação da palavra-passe e do formulário de contacto. Sem eles, os emails não são enviados: aparecem no terminal da API.
3. No terminal, dentro da pasta `backend`:

```bash
npm install     # só da primeira vez (e sempre que o package.json mudar)
npm run dev     # arranca a API na porta 3000 (reinicia sozinha quando gravas um ficheiro)
```

4. Abrir http://localhost:3000/api/v1/saude no navegador. Deve mostrar `{"api":"ok","bd":"ok"}`.
5. Abrir a documentação, http://localhost:3000/api/v1/docs. Tem todas as rotas, com os dados que cada uma recebe e devolve, e permite experimentá-las:
   1. Em `POST /api/v1/tokens`, carregar em **Try it out** e entrar com o admin: `admin@dentallab.local`, palavra-passe `Admin#2026`.
   2. Copiar o `token` da resposta, carregar em **Authorize** (no topo) e colá-lo.
   3. A partir daí, as outras rotas já funcionam.

   O mesmo contrato, em JSON (OpenAPI 3), está em http://localhost:3000/api/v1/docs/json.

## Base de dados no pgAdmin

A base de dados chama-se **`abd_lab_cd`**. Para a criar:

1. No pgAdmin, criar uma base de dados vazia `abd_lab_cd`.
2. No **Query Tool** dessa BD, correr `ModelosBaseDeDados/sql/script_completo.sql` (tabelas, vistas, funções, procedimentos, triggers e dados iniciais).
3. Opcional: correr `ModelosBaseDeDados/sql/07_dados_exemplo.sql`, que cria uma colaboradora, uma clínica (`clinica.teste@dentallab.local` / `Clinica#2026`) e ordens de exemplo.

Como mudar a BD, e o que é cada ficheiro: ver [ModelosBaseDeDados/README.md](../ModelosBaseDeDados/README.md).

## Base de dados no Supabase

A BD partilhada do grupo está no Supabase (criada com o mesmo `script_completo.sql`). Para a API a usar:

1. No Supabase, carregar no botão **Connect** (no topo do projeto) e escolher **Session pooler**. Copiar o endereço (URI), que começa por `postgresql://`.
2. No `.env`, pôr esse endereço em `DB_URL`, trocando `[YOUR-PASSWORD]` pela palavra-passe da BD, e `DB_SSL=true` (o Supabase só aceita ligações cifradas). Exemplo no `.env.example`.
   - A palavra-passe da BD é a que se escolheu ao criar o projeto. Se ninguém se lembrar: **Project Settings → Database → Reset database password**.
   - Se a palavra-passe tiver `@`, `#`, `/`, `?` ou `%`, o endereço fica mal lido: o mais simples é escolher uma só com letras e números.
3. A API deve ligar-se com o utilizador `api_dentallab` (só lê as vistas e executa as funções), e não com o `postgres`: ver [Utilizador da API](../ModelosBaseDeDados/README.md#utilizador-da-api-api_dentallab).
4. Em **Project Settings → Data API**, desligar o **Data API**. O Supabase publica sozinho as tabelas do esquema `public` numa API dele; o DentalLab não a usa (tem a sua), e ligada expunha as tabelas a quem tivesse a chave do projeto.

Cuidados, por ser partilhada:

- Desenvolve-se e testa-se na BD do próprio PC. Na do Supabase só entram as mudanças que já estão na `main`, com os ficheiros de `ModelosBaseDeDados/atualizacoes/` (pela ordem e uma só vez).
- O administrador criado pelo `06_dados_iniciais.sql` tem a palavra-passe que está neste README. Antes de pôr o site ou a app a usar esta BD, muda-se (`PUT /api/v1/conta/palavra-passe`).

## Online: API no Render e site no Vercel

A API está no Render e o site no Vercel (planos gratuitos), ligados à BD do Supabase. Cada merge na `main` volta a publicá-los sozinho.

**No Supabase (uma vez):**

1. Em **Storage**, criar um bucket chamado `ficheiros`, **privado** (sem "Public bucket"). É onde ficam as fotografias e os STL, porque o disco do Render apaga-se sempre que a API reinicia.
2. Em **Project Settings → API Keys**, copiar uma **Secret key** (começa por `sb_secret_`). Dá acesso a tudo: só vai para o Render e para o `.env`, nunca para o Git nem para mensagens.

**A API** (Render → **New → Web Service**, ligado ao repositório do GitHub):

- Branch `main`, Root Directory `backend`, Build Command `npm install`, Start Command `npm start`, Instance Type **Free**.
- Health Check Path: `/api/v1/saude`.
- Environment: `DB_URL` e `DB_SSL=true` (como acima), `JWT_SEGREDO` (um novo, gerado como diz o `.env.example`), `SUPABASE_URL` e `SUPABASE_CHAVE_SECRETA`, `BREVO_CHAVE_API`, `EMAIL_REMETENTE` e `EMAIL_LABORATORIO` (os emails), e `CORS_ORIGENS` e `URL_SITE` com o endereço do site no Vercel. O `PORT` não é preciso: o Render indica-o à API.

**O site** (Vercel → **Add New → Project**, o mesmo repositório):

- Root Directory `frontend/web`. O Vercel reconhece o Vite sozinho (Build `npm run build`, Output `dist`).
- Environment Variables: `VITE_URL_API=/api/v1`.
- O [`frontend/web/vercel.json`](../frontend/web/vercel.json) passa os pedidos de `/api/...` à API no Render.
  O cookie da sessão é `SameSite=Strict`: o navegador só o envia ao próprio site. Assim, o navegador só fala com o site, e o Vercel passa os pedidos de `/api` à API.
  Se o endereço da API mudar, muda-se lá.

**A app** fala diretamente com a API (não usa cookies): `urlApi` em `lib/comum/configuracao.dart` passa a ser `https://<endereço da API>.onrender.com/api/v1`.

Limites do plano gratuito:

- A API adormece depois de 15 minutos sem pedidos. O primeiro pedido a seguir demora cerca de um minuto; os outros são normais.
- O Render gratuito não deixa enviar emails por SMTP. Por isso, online, os emails vão pelo **Brevo** (gratuito, 300 por dia): `BREVO_CHAVE_API` e `EMAIL_REMETENTE` (um remetente confirmado no Brevo) no Render. Sem a chave, os emails não saem e aparecem em **Logs**, no Render.
- O Supabase gratuito põe o projeto em pausa depois de uma semana sem uso. Volta a ligar-se no painel do Supabase.

## Organização

```text
src/
  servidor.ts           só arranca a API
  app.ts                constrói a API: liga os plugins e os módulos (construirApp)
  configuracao.ts       lê o ficheiro .env
  comum/                peças usadas por todos os módulos
    bd.ts               ligação à base de dados: ler (bd.query) e escrever (escreverComo)
    acesso.ts           controlo de acesso às rotas (exigirLogin, exigirCargo)
    armazenamento.ts    onde ficam os ficheiros enviados: Supabase Storage ou uma pasta do PC
    erros.ts            formato das respostas de erro e mensagens em português
    esquemas.ts         peças dos esquemas usadas por todos os módulos (id no endereço, respostas, erros)
    respostas.ts        respostas de sucesso com regras (201 com Location) e o prefixo /api/v1
  plugins/              peças do Fastify ligadas uma vez, para toda a API
    cache.ts            Cache-Control em todas as respostas
    cors.ts             sites React autorizados
    documentacao.ts     documentação da API (OpenAPI), em /api/v1/docs
    jwt.ts              tokens de login
    tratamento-erros.ts respostas de erro e rota inexistente
    validacao.ts        confirma os dados dos pedidos com os esquemas
  modulos/              um por área
    cargos/
      cargos.rotas.ts     as rotas: quem pode, o que se lê ou escreve na BD
      cargos.esquemas.ts  os dados que cada rota recebe e devolve
    saude/  autenticacao/  conta/  clientes/  alteracoes-cliente/  utilizadores/  contactos/
    tipos-trabalho/  etapas/  ordens/  trabalhos/  comentarios/  notificacoes/  ficheiros/  auditoria/  laboratorio/   (iguais)
```

Os nomes seguem os da app (`lib/comum`, `lib/autenticacao`, `configuracao.dart`) e os do servidor de AI3 (`servidor.js`).

**Acrescentar uma área nova** (ex.: ordens):
1. Criar a pasta `src/modulos/ordens/` com os ficheiros `ordens.rotas.ts` e `ordens.esquemas.ts`, iguais aos outros.
2. No `ordens.esquemas.ts`, descrever cada rota: o que recebe (`params`, `querystring`, `body`) e o que devolve (`response`). Com isto, a API recusa dados errados (400, com `detalhes`) e a rota aparece na documentação.
3. A resposta só leva os campos que estão no esquema. Se acrescentarem uma coluna à vista, acrescentem-na também ao esquema (ex.: `esquemaCargo`), senão não aparece na resposta.
4. Registar o módulo no `app.ts`: `app.register(rotasOrdens, versao1);`.

As regras de negócio ficam na base de dados (funções e procedimentos). Por isso, cada rota só verifica quem pode fazer o pedido, lê de uma vista ou chama uma função, e devolve a resposta. Não há camadas (controller, service, repository) por cima.

## Como usar a API no frontend (React e Flutter)

O site, o backoffice (React) e a app (Flutter) usam a mesma API, com os mesmos pedidos e as mesmas respostas.

### 1. Endereço da API

**Por omissão, a app e o site usam a API online (Render), com os dados reais do Supabase**, mesmo ao correrem no PC (debug):

- app: `urlApi` em `lib/configuracao.dart` é `https://dentallab-3ldt.onrender.com/api/v1`. O `flutter test` usa sempre os dados de demonstração;
- site: o endereço é `/api/v1`, no próprio site. No PC (`npm run dev`), o Vite passa estes pedidos ao Render (`vite.config.ts`); online, é o Vercel (`vercel.json`). Assim o cookie da sessão funciona nos dois casos.

O que se cria a testar fica na BD partilhada, e todos o veem. Para testar com a API do próprio PC (por exemplo, SQL novo ainda sem merge):

- site: no `.env` do site, `DESTINO_API=http://localhost:3000`;
- app: o `urlApi` da tabela abaixo.

A API tem de estar a correr (`npm run dev`) no PC:

| De onde | Endereço |
| --- | --- |
| React (site), no PC | `DESTINO_API=http://localhost:3000` no `.env` do site (o site continua a pedir a `/api/v1`) |
| Flutter, no emulador Android | `http://10.0.2.2:3000/api/v1` (endereço especial que aponta para o PC) |
| Flutter, no simulador iOS | `http://localhost:3000/api/v1` |
| Flutter, num telemóvel real | `http://<IP do PC>:3000/api/v1`. O IP aparece no terminal ao correr `npm run dev` (o que não é `127.0.0.1`). O telemóvel tem de estar na **mesma rede Wi-Fi** |

- Guarda o endereço num único sítio do projeto (uma constante ou uma variável de ambiente), para mudar facilmente quando a API for para o servidor.
- **Telemóvel real:**
  - Na primeira vez, o Windows pergunta se o Node.js pode aceder à rede: escolhe "Redes privadas".
  - As redes da escola costumam impedir que os aparelhos falem entre si. Se o telemóvel não chegar à API, usa o emulador ou o hotspot do telemóvel.
- **Flutter com `http://` (sem `s`):**
  - No Android, durante o desenvolvimento, é preciso acrescentar `android:usesCleartextTraffic="true"` à tag `<application>` do `android/app/src/main/AndroidManifest.xml`.
  - No iOS, é preciso uma exceção `NSAppTransportSecurity` no `Info.plist`.
- **React:** a porta do site tem de estar no `CORS_ORIGENS` do `.env` da API. Já lá estão a 5173 e a 5174, que são as do Vite. Sem isso, o navegador bloqueia os pedidos.

### 2. Entrar e sair

O site e a app entram de formas diferentes, como nas aulas de AI3:

| | Site (React) | App (Flutter) |
| --- | --- | --- |
| Entrar | `POST /api/v1/sessao` | `POST /api/v1/tokens` |
| Onde fica o token | Num cookie `HttpOnly`, que o navegador guarda e envia sozinho. O JavaScript da página não o vê | Vem na resposta, `{ "token", "utilizador" }`. A app guarda-o no SQFLite |
| Nos outros pedidos | `fetch(..., { credentials: 'include' })` | Cabeçalho `Authorization: Bearer <token>` |
| Ao abrir | `GET /api/v1/sessao`: 200, a sessão continua; 401, mostrar o login | `GET /api/v1/sessao` com o token guardado: 200, continua; 401, apagar o token e mostrar o login |
| Sair | `DELETE /api/v1/sessao` (apaga o cookie) | Apagar o token guardado |

- Os dois enviam `{ "email": "...", "password": "..." }` e recebem quem entrou: `{ "id", "nome", "cargo", "cliente_id", "email", "password_temporaria" }` (na app, dentro de `utilizador`).
- Usa o `cargo` (`Administrador`, `Colaborador` ou `Cliente`) para escolher que ecrãs mostrar. Quem decide o que cada cargo pode fazer é a API; o frontend só esconde o que não faz sentido mostrar.
- Se `password_temporaria` for `true`, leva a pessoa para um ecrã de mudar a palavra-passe (`PUT /api/v1/conta/palavra-passe`) antes de continuar.
- Ao entrar: 401 é "email ou palavra-passe incorretos"; 403 é conta desativada ou ainda por aprovar. Nos dois, mostra-se a `mensagem`.
- O login dura 7 dias. Depois disso, a API responde 401 e é preciso entrar outra vez.
- **Esqueci-me da palavra-passe** (site):
  1. `POST /api/v1/recuperacoes` com `{ "email": "..." }`. A resposta é sempre 204 (não diz se o email tem conta), por isso o site mostra sempre algo como "Se o email tiver conta, vai receber um link".
  2. O email leva o link `<site>/#/recuperar?codigo=...`, válido durante 1 hora. Essa página do site pede a palavra-passe nova e envia `POST /api/v1/recuperacoes/concluir` com `{ "codigo": "...", "password_nova": "..." }`.
  3. 204: mostrar "Palavra-passe alterada" e ir para o login. 400: o link já não serve (expirou ou já foi usado); pedir outro.

**React (`fetch`):**

```js
const API = 'http://localhost:3000/api/v1';

// Entrar: a API guarda a sessão num cookie; o corpo traz quem entrou
const resposta = await fetch(`${API}/sessao`, {
  method: 'POST',
  credentials: 'include',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ email, password }),
});
const dados = await resposta.json();
if (!resposta.ok) {
  mostrarErro(dados.mensagem); // a mensagem já vem pronta a mostrar
}

// Qualquer outro pedido: credentials: 'include' faz o navegador enviar o cookie
const cargos = await fetch(`${API}/cargos`, { credentials: 'include' });

// Sair
await fetch(`${API}/sessao`, { method: 'DELETE', credentials: 'include' });
```

**Flutter (pacote `http`):**

```dart
import 'dart:convert';
import 'package:http/http.dart' as http;

const api = 'http://10.0.2.2:3000/api/v1';

// Entrar
final resposta = await http.post(
  Uri.parse('$api/tokens'),
  headers: {'Content-Type': 'application/json'},
  body: jsonEncode({'email': email, 'password': password}),
);
final dados = jsonDecode(resposta.body);
if (resposta.statusCode != 200) {
  mostrarErro(dados['mensagem']); // a mensagem já vem pronta a mostrar
} else {
  final token = dados['token']; // guardar no SQFLite
}

// Qualquer outro pedido
final cargos = await http.get(
  Uri.parse('$api/cargos'),
  headers: {'Authorization': 'Bearer $token'},
);
```

### 3. Pedidos e respostas

- Os dados vão e vêm em **JSON**.
- Os nomes dos campos são os das colunas da BD (snake_case): `prazo_entrega`, `cliente_id`, ...
- **`Content-Type: application/json` só se envia nos pedidos com corpo** (`POST`, `PUT` e `PATCH`). Num `DELETE` sem corpo, esse cabeçalho dá erro 400.
- **Alterar um registo é `PATCH`**, só com os campos que mudam (ex.: `PATCH /api/v1/clientes/5` com `{ "telefone": "232000000" }`). Os outros ficam como estão.
- **Campos:** um campo que a rota não conhece dá 400 (ex.: `morada` em vez de `morada_faturacao`), e os tipos têm de estar certos (`"cargo_id": 2`, não `"2"`; `"ativo": true`, não `"true"`).
- **Datas:**
  - as datas sem hora vêm como `"2026-11-20"`;
  - as datas com hora vêm em ISO, `"2026-11-04T10:30:00.000Z"`, em UTC, e convertem-se para a hora local ao mostrar.
- **Ids:** vêm como números.
- **Respostas de sucesso:**

  | Situação | Código | Corpo |
  | --- | --- | --- |
  | Lista | 200 | `[ {...}, {...} ]` |
  | Um registo | 200 | `{...}` |
  | Criado | 201 | `{ "id": 5 }`, mais o cabeçalho `Location` com o endereço do registo novo (ex.: `/api/v1/cargos/5`) |
  | Alterado ou ação (ex.: aprovar) | 200 | `{ "id": 5 }` |
  | Apagado ou desativado (`DELETE`) | 204 | Sem corpo |
- **Cache (`Cache-Control`):** todas as respostas dizem se o navegador as pode guardar.

  | Resposta | `Cache-Control` | O que quer dizer |
  | --- | --- | --- |
  | Leituras (`GET`) de quem tem login | `private, no-cache` | Só o próprio navegador a pode guardar, e tem de confirmar com a API antes de a reutilizar |
  | Escritas, login, sessão (`/sessao`), saúde e todos os erros | `no-store` | Nunca se guarda |
  | Dados públicos, iguais para todos | `public, max-age=...` | Pode guardar-se e reutilizar-se durante esse tempo (só nas rotas que o indicarem) |

  É com isto que o service worker do site decide o que pode guardar.

### 4. Erros

Todas as respostas de erro têm este formato (o mesmo das aulas de AI3):

```json
{ "codigo": 409, "mensagem": "Já existe um cliente com o NIF 509990010" }
```

```json
{
  "codigo": 400,
  "mensagem": "Os dados enviados não são válidos.",
  "detalhes": [
    { "campo": "nif", "problema": "Tem de ter 9 algarismos." },
    { "campo": "password", "problema": "Tem de ter pelo menos 8 caracteres." }
  ]
}
```

- `codigo`: o mesmo número do código HTTP da resposta.
- `mensagem`: está em português e pode mostrar-se diretamente ao utilizador.
- `detalhes`: só aparece quando os dados enviados não cumprem as regras da rota. Traz todos os problemas de uma vez, para mostrar cada um ao pé do seu campo.

| Código | Significa | O que o frontend deve fazer |
| --- | --- | --- |
| 400 | Dados inválidos (ex.: "Os dados enviados não são válidos.", com `detalhes`) | Mostrar a mensagem e, se vier `detalhes`, o problema ao pé de cada campo |
| 401 | Sem sessão, sessão expirada ou conta desativada | Voltar ao ecrã de login (na app, apagar o token guardado) |
| 403 | O cargo não tem permissão (ou a BD não deixa, ex.: concluir uma etapa que outra pessoa assumiu); ou, no login, a conta está desativada ou ainda por aprovar | Mostrar a mensagem |
| 404 | O registo não existe | Mostrar a mensagem, ou voltar à lista |
| 409 | Conflito: já existe um registo com esse valor (ex.: "Já existe um cliente com este NIF"), ou o registo não está no estado certo (ex.: "Esta conta já está aprovada") | Mostrar a mensagem (e, se for preciso, recarregar os dados) |
| 413 | O pedido é demasiado grande | Mostrar a mensagem |
| 415 | Os dados não foram enviados em JSON | Erro do programador: enviar `Content-Type: application/json` |
| 500 | Erro inesperado na API | Mostrar "Ocorreu um erro inesperado. Tente novamente." |
| 503 | A API não consegue ligar-se à base de dados | Mostrar a mensagem e tentar mais tarde |

O 401 traz o cabeçalho `WWW-Authenticate`:
- `Bearer` quando não veio token (nem o cookie da sessão);
- `Bearer error="invalid_token"` quando o token é falso, expirou, ou a conta foi desativada.

As mensagens das funções da BD (`RAISE EXCEPTION`) chegam tal como foram escritas no pgAdmin, com o código 400; ou 404 e 409, quando a função indica que o registo não existe, que já existe ou que não está no estado certo (regra no início do `03_funcoes.sql`). Com `ERRCODE = '42501'` (sem permissão) a API responde 403; com `'22023'` (parâmetro inválido), 400.

Ao **entrar** (`POST /sessao` ou `POST /tokens`), o 401 significa "email ou palavra-passe incorretos". Aí mostra-se a mensagem, sem apagar nada.

## Rotas

Resumo. Os campos de cada rota, os obrigatórios e as respostas possíveis estão na documentação (http://localhost:3000/api/v1/docs).

| Rota | O que faz |
| --- | --- |
| `GET /api/v1/saude` | Verifica a API e a ligação à BD |
| `POST /api/v1/registos` | Público. Uma clínica regista-se: `{ "nome", "nif", "morada_faturacao", "telefone", "email", "password" }`. A conta fica à espera de aprovação |
| `POST /api/v1/tokens` | App: entrar com `{ "email", "password" }`. Devolve `{ token, utilizador }` |
| `POST /api/v1/sessao` | Site: entrar com `{ "email", "password" }`. Guarda a sessão num cookie e devolve quem entrou |
| `GET /api/v1/sessao` | Quem está ligado (cookie ou token) |
| `DELETE /api/v1/sessao` | Site: sair (apaga o cookie) |
| `POST /api/v1/recuperacoes` | Público. Pede o link para escolher uma palavra-passe nova: `{ "email" }`. Responde sempre 204 |
| `POST /api/v1/recuperacoes/concluir` | Público. Escolhe a palavra-passe nova com o código do link: `{ "codigo", "password_nova" }` |
| `PUT /api/v1/conta/palavra-passe` | Muda a palavra-passe de quem está ligado: `{ "password_atual": "...", "password_nova": "..." }` |
| `GET /api/v1/cargos` | Lista os cargos, que são fixos: Administrador, Colaborador e Cliente (login) |
| `GET /api/v1/clientes` | Lista as clínicas (Administrador) |
| `GET /api/v1/clientes/:id` | Mostra uma clínica (Administrador; uma clínica só a sua) |
| `POST /api/v1/clientes` | Cria uma clínica, sem conta de acesso: `{ "nome", "nif", "morada_faturacao", "email", "telefone" }` (Administrador) |
| `PATCH /api/v1/clientes/:id` | Altera uma clínica (só os campos que vierem); `"ativo": false/true` desativa ou reativa a clínica e as contas dela (Administrador) |
| `DELETE /api/v1/clientes/:id` | Desativa a clínica e as contas dela (Administrador) |
| `POST /api/v1/alteracoes-cliente` | A clínica pede para mudar os seus dados: `{ "nome", "morada_faturacao", "email", "telefone" }`, só os que mudam (Cliente) |
| `GET /api/v1/alteracoes-cliente` | Pedidos de alteração; `?estado=pendente` só os que estão à espera (Administrador: todos; Cliente: os seus) |
| `GET /api/v1/alteracoes-cliente/:id` | Um pedido de alteração (Administrador; Cliente: só os seus) |
| `POST /api/v1/alteracoes-cliente/:id/aprovar` | Aprova: os dados novos passam para a clínica (Administrador) |
| `POST /api/v1/alteracoes-cliente/:id/rejeitar` | Rejeita: `{ "motivo_rejeicao": "..." }` (Administrador) |
| `GET /api/v1/utilizadores` | Lista as contas, com a carga de cada pessoa do laboratório (`etapas_em_curso`, `trabalhos_por_acabar`, `etapas_concluidas_mes`, `disponibilidade`; `null` nas clínicas); `?por_aprovar=true` só as que estão à espera de aprovação (Administrador) |
| `GET /api/v1/utilizadores/:id` | Mostra uma conta (Administrador) |
| `POST /api/v1/utilizadores` | Cria uma conta já aprovada: `{ "nome", "email", "cargo_id", "cliente_id", "password" }`; a palavra-passe é temporária (Administrador) |
| `PATCH /api/v1/utilizadores/:id` | Altera uma conta (só os campos que vierem); com `"password"`, define uma nova palavra-passe temporária; `"ausente"` marca uma pessoa do laboratório como ausente: não assume etapas nem lhe atribuem etapas (Administrador) |
| `DELETE /api/v1/utilizadores/:id` | Desativa uma conta ou recusa um registo; não pode ser a própria (Administrador) |
| `POST /api/v1/utilizadores/:id/aprovar` | Aprova uma conta à espera (Administrador) |
| `GET /api/v1/tipos-trabalho` | Tipos de trabalho: o Administrador vê todos, os outros só os ativos (aberta a todos: sem login, só os ativos). `?so_ativos=true`: só os ativos para todos, com `Cache-Control: public` |
| `POST /api/v1/tipos-trabalho` | Cria um tipo de trabalho: `{ "nome", "descricao" }` (Administrador) |
| `PATCH /api/v1/tipos-trabalho/:id` | Altera um tipo; `"ativo": true` reativa-o (Administrador) |
| `DELETE /api/v1/tipos-trabalho/:id` | Desativa um tipo de trabalho (Administrador) |
| `GET /api/v1/tipos-trabalho/:id/etapas` | Etapas do tipo, pela ordem (Administrador e Colaborador) |
| `PUT /api/v1/tipos-trabalho/:id/etapas` | Substitui a lista de etapas do tipo: `{ "etapas": [3, 1, 5] }` (Administrador) |
| `GET /api/v1/etapas` | Etapas de produção do catálogo, também as desativadas (Administrador) |
| `POST /api/v1/etapas` | Cria uma etapa: `{ "nome", "descricao" }` (Administrador) |
| `PATCH /api/v1/etapas/:id` | Altera uma etapa; `"ativa": true` reativa-a (Administrador) |
| `DELETE /api/v1/etapas/:id` | Desativa uma etapa (Administrador) |
| `GET /api/v1/ordens` | Ordens (encomendas), com os trabalhos, a `natureza` (FISICO ou DIGITAL), a `referencia`, o `estado_cliente` (o estado resumido da clínica) e a `situacao_prazo`; `?estado=...` filtra (Cliente: só as suas; Administrador: todas; Colaborador: todas menos as "Em avaliação" e "Rejeitado") |
| `GET /api/v1/estados-ordem` | Lista os 8 estados de uma ordem, que são fixos, pela ordem do processo (login) |
| `GET /api/v1/ordens/resumo` | Os números do painel: por receber, em produção, em espera, concluídas no mês, perto do prazo e atrasadas (laboratório) |
| `GET /api/v1/ordens/:id` | Uma ordem, com os trabalhos e o progresso (`etapas_concluidas` e `etapas_total`) (Cliente: só as suas; Colaborador: 404 nas "Em avaliação" e "Rejeitado") |
| `POST /api/v1/ordens` | Cria a encomenda com os trabalhos, de uma vez (`fn_criar_encomenda`): `{ "nome_medico_responsavel", "natureza", ..., "trabalhos": [{ "tipo_trabalho_id", "cor", "dentes" }] }`; a `natureza` (FISICO ou DIGITAL) é obrigatória e vale para todos os trabalhos; a `data_proxima_consulta` é obrigatória e de hoje em diante (Cliente; o Administrador indica o `cliente_id`) |
| `PATCH /api/v1/ordens/:id` | Altera os dados da ordem: médico, paciente, consulta, observações, prazo, natureza (Administrador) |
| `POST /api/v1/ordens/:id/aceitar` | Aceita a ordem "Em avaliação": `{ "prazo_entrega" }` (Administrador) |
| `POST /api/v1/ordens/:id/estado` | Muda o estado: `{ "estado", "motivo" }`; "Em espera" e "Rejeitado" precisam de motivo; só as mudanças do `pr_mudar_estado_ordem` (as outras dão 409) (Administrador; o Colaborador só pode passar a "Em espera", "Por iniciar" ou "Em processamento", ou seja, standby e retomar: os outros estados dão 403) |
| `PATCH /api/v1/trabalhos/:id` | Altera um trabalho: cor, dentes (Administrador) |
| `POST /api/v1/trabalhos/:id/reabrir` | Reabre um trabalho de uma ordem concluída ou entregue: `{ "motivo", "prazo_entrega", "etapas": [ids] }`; a ordem volta a "Em processamento" e as etapas repetem-se. Tudo no `pr_reabrir_trabalho` (Administrador) |
| `GET /api/v1/trabalhos` | Trabalhos com as etapas de produção, os dados da ordem e quem tem a etapa atual; `?abertos=true` só os de ordens por acabar (laboratório; o Colaborador não vê os das ordens "Em avaliação" e "Rejeitado", nem as notas e ficheiros deles) |
| `GET /api/v1/trabalhos/:id` | Um trabalho, com as etapas (laboratório) |
| `POST /api/v1/etapas-trabalho/:id/assumir` | Assume e começa a etapa (laboratório; uma etapa atribuída a outra pessoa só ela a assume; quem está ausente não assume) |
| `POST /api/v1/etapas-trabalho/:id/concluir` | Conclui a etapa: `{ "atribuicao": "livre" \| "eu" \| "outro", "colaborador_id", "destino": "avancar" \| "prova", "nota" }` (quem a assumiu, ou o Administrador). Com "eu" e "avancar" a etapa seguinte fica logo iniciada; a `nota` (opcional) fica como nota interna ligada à etapa. Tudo no `pr_concluir_etapa` |
| `GET /api/v1/ordens/:id/comentarios` | Mensagens da ordem, entre a clínica e o laboratório (Cliente: só as suas ordens) |
| `POST /api/v1/ordens/:id/comentarios` | Escreve uma mensagem na ordem: `{ "conteudo", "ficheiros" }` (`ficheiros`: ids dos anexos já enviados, opcional). Responde 201 com a mensagem |
| `GET /api/v1/trabalhos/:id/notas` | Notas internas do trabalho; a clínica não as vê (laboratório) |
| `POST /api/v1/trabalhos/:id/notas` | Escreve uma nota interna: `{ "conteudo", "ficheiros", "etapa_trabalho_id" }` (laboratório; a etapa, opcional, liga a nota a essa etapa) |
| `DELETE /api/v1/comentarios/:id` | Apaga a mensagem ou nota e os seus anexos (quem a escreveu, ou o Administrador) |
| `GET /api/v1/notificacoes` | As minhas notificações, as mais recentes primeiro; `?por_ler=true` só as por ler |
| `POST /api/v1/notificacoes/:id/lida` | Marca uma notificação como lida |
| `POST /api/v1/notificacoes/lidas` | Marca todas como lidas |
| `POST /api/v1/ordens/:id/ficheiros?tipo=STL` | Envia um ficheiro para a ordem (multipart/form-data, campo `ficheiro`, até 50 MB); `tipo`: STL, Fotografia, Documento ou Outro |
| `POST /api/v1/trabalhos/:id/ficheiros?tipo=Fotografia` | Envia um ficheiro interno do trabalho (laboratório) |
| `GET /api/v1/ordens/:id/ficheiros` | Ficheiros da ordem (Cliente: só as suas) |
| `GET /api/v1/trabalhos/:id/ficheiros` | Ficheiros do trabalho (laboratório) |
| `GET /api/v1/ficheiros/:id` | Descarrega o ficheiro, com o nome original |
| `DELETE /api/v1/ficheiros/:id` | Apaga o ficheiro (quem o enviou, ou o Administrador). O anexo de uma nota dá 409: apaga-se com a nota |
| `GET /api/v1/auditoria` | Registo de Atividades, por páginas: `?pagina`, `tamanho`, `de`, `ate`, `utilizador_id`, `entidade`, `tipo_acao`, `pesquisa` (Administrador) |
| `GET /api/v1/colaboradores` | Pessoas ativas do laboratório, com o `ausente` e a carga (`etapas_em_curso`, `trabalhos_por_acabar`, `etapas_concluidas_mes`, `disponibilidade`), para atribuir etapas (laboratório) |
| `GET /api/v1/laboratorio` | Os dados do laboratório: nome, NIF, morada, telefone, email e apresentação (público, sem login) |
| `PATCH /api/v1/laboratorio` | Altera os dados do laboratório (só os campos que vierem) (Administrador) |
| `POST /api/v1/contactos` | Público. Formulário de contacto do site: `{ "clinica", "nome", "email", "telefone", "assunto", "mensagem" }`. Vai por email para o laboratório; 503 se o email falhar |

## Comandos

| Comando | O que faz |
| --- | --- |
| `npm run dev` | Arranca a API e reinicia-a sempre que gravas um ficheiro |
| `npm start` | Arranca a API (sem reiniciar sozinha) |
| `npm run typecheck` | Verifica se há erros de TypeScript |
