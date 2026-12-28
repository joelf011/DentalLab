# Base de dados DentalLab (`abd_lab_cd`)

A base de dados do projeto chama-se **`abd_lab_cd`** (PostgreSQL 12 ou mais recente). É a mesma para todos: no PC de cada um e no Supabase (a BD partilhada do grupo; como ligar a API: [backend/README.md](../backend/README.md#base-de-dados-no-supabase)).

## Ficheiros

| Ficheiro | O que tem |
| --- | --- |
| `sql/01_tabelas.sql` | 18 tabelas e índices |
| `sql/02_vistas.sql` | Vistas `vw_*` (a API lê sempre destas) |
| `sql/03_funcoes.sql` | Funções `fn_*` (CRUD de cada entidade, login, registo de clínica...) |
| `sql/04_procedimentos.sql` | Procedimentos `pr_*` (aceitar ordem, mudar estado, iniciar/concluir etapa...) |
| `sql/05_triggers.sql` | Triggers: auditoria, notificações, datas e validações automáticas |
| `sql/06_dados_iniciais.sql` | Cargos, estados, tipos de ficheiro e o administrador |
| `sql/07_dados_exemplo.sql` | Dados para experimentar (opcional; corre-se à parte) |
| `sql/script_completo.sql` | Os ficheiros 01 a 06 juntos, numa só transação. **Não se edita à mão**: é gerado pelo `juntar.py` |
| `sql/juntar.py` | Gera o `script_completo.sql` |
| `sql/testes/` | Testes das funções, procedimentos e triggers. Desfazem tudo no fim (`ROLLBACK`); o resultado aparece no separador **Messages** do pgAdmin |
| `atualizacoes/` | Uma BD já criada fica igual à do `script_completo.sql` atual, sem perder os dados. Cada ficheiro corre-se uma vez, pela ordem dos números |
| `permissoes/utilizador_api.sql` | O utilizador da BD só para a API (`api_dentallab`): lê as vistas e executa as funções e os procedimentos, sem acesso às tabelas (ver abaixo) |
| `modelofisico.sql`, `modeloconceptual*.plantuml` | Modelos originais (documentação; não se correm) |

## Criar a base de dados

1. No pgAdmin, criar uma base de dados vazia chamada `abd_lab_cd`.
2. No **Query Tool** dessa BD, abrir `sql/script_completo.sql` e correr tudo (F5).
3. Opcional: abrir `sql/07_dados_exemplo.sql` e correr. Pode correr-se mais do que uma vez.
   Cria dados para a demonstração: 3 clínicas (uma ainda por aprovar), 3 colaboradores (uma ausente),
   10 encomendas em todos os estados (uma atrasada e uma em prova), um pedido de alteração de dados por decidir
   e notas de transição entre etapas. Tudo é feito com as funções e os procedimentos, por isso os triggers,
   as notificações e a auditoria ficam como na aplicação. Contas:

   | Email | Palavra-passe | Cargo |
   | --- | --- | --- |
   | `admin@dentallab.local` | `Admin#2026` | Administrador |
   | `ana@dentallab.local` | `Admin#2026` | Colaborador |
   | `bruno@dentallab.local` | `Admin#2026` | Colaborador |
   | `carla@dentallab.local` | `Admin#2026` | Colaborador (ausente) |
   | `clinica.teste@dentallab.local` | `Clinica#2026` | Cliente |
   | `clinica.sorriso@dentallab.local` | `Clinica#2026` | Cliente |
   | `consultorio.mendes@dentallab.local` | `Clinica#2026` | Cliente (por aprovar: ainda não entra) |

## Utilizador da API (`api_dentallab`)

A API não usa o `postgres` (dono de tudo): usa o `api_dentallab`, que só pode ler as vistas `vw_*` e executar as funções `fn_*` e os procedimentos `pr_*`.
Não consegue ler nem mudar as tabelas diretamente, nem criar, alterar ou apagar nada.
O script também tira as permissões que o Supabase dá por omissão aos seus papéis (`anon`, `authenticated`, `service_role`) no esquema `public`.

1. No **SQL Editor** do Supabase (ou no **Query Tool** do pgAdmin, na BD do PC), com o `postgres`, correr `permissoes/utilizador_api.sql`.
   As funções e os procedimentos passam a correr com as permissões do dono (`SECURITY DEFINER`), com o `search_path` fixo.
2. Dar a palavra-passe ao utilizador, no mesmo sítio (só letras e números; não vai para o Git nem para mensagens):
   ```sql
   ALTER ROLE api_dentallab PASSWORD 'a palavra-passe escolhida';
   ```
3. Na ligação da API (`.env` e Environment do Render), trocar o utilizador e a palavra-passe da BD:
   - Supabase: no `DB_URL`, o utilizador passa de `postgres.<id do projeto>` para `api_dentallab.<id do projeto>` (o resto do endereço fica igual);
   - BD do PC: `DB_USER=api_dentallab` e `DB_PASSWORD=` essa palavra-passe.
4. Confirmar que a API responde: `GET /api/v1/saude` dá `"bd": "ok"`, e entrar no site.
   Se algo falhar, volta-se a pôr o `DB_URL` antigo (com o `postgres`): a BD continua a funcionar com ele.

**Depois de cada ficheiro de `atualizacoes/`, corre-se outra vez o `permissoes/utilizador_api.sql`**: o `CREATE OR REPLACE` de uma função tira-lhe o `SECURITY DEFINER`, e as vistas e funções novas ainda não têm as permissões.

## Mudar a base de dados

1. Editar o ficheiro numerado certo (`01` a `06`), nunca o `script_completo.sql`.
   - Se mudares os **parâmetros** de uma função ou procedimento, faz primeiro `DROP FUNCTION` ou `DROP PROCEDURE` da versão antiga. Senão ficam duas.
   - Numa vista, as colunas novas só podem ir para o fim.
2. Os erros das funções (`RAISE EXCEPTION`) seguem a regra dos códigos explicada no início do `sql/03_funcoes.sql` (404, 409 ou 400 na API).
3. Voltar a gerar o script completo:
   ```bash
   python ModelosBaseDeDados/sql/juntar.py
   ```
4. Criar o ficheiro de atualização em `atualizacoes/`, com o número seguinte: o `ALTER TABLE` das colunas novas e as vistas, funções e triggers que mudaram (ver os que já lá estão).
   Tem de poder correr duas vezes sem dar erro (`IF NOT EXISTS`, `DROP ... IF EXISTS`, `CREATE OR REPLACE`).
5. Testar na tua BD: correr o ficheiro de atualização e os testes de `sql/testes/`.
   Se a tua BD usa o `api_dentallab`, correr depois o `permissoes/utilizador_api.sql`.
6. No PR, dizer que ficheiro de atualização os outros têm de correr. Na BD do Supabase, corre-se depois do merge na `main`, e a seguir o `permissoes/utilizador_api.sql`.
