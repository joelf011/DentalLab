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
| `entrega/utilizador_api.sql` | O utilizador da BD só para a API (`api_dentallab`): lê as vistas e executa as funções e os procedimentos, sem acesso às tabelas. Só para a entrega (ver abaixo) |
| `modelofisico.sql`, `modeloconceptual*.plantuml` | Modelos originais (documentação; não se correm) |

## Criar a base de dados

1. No pgAdmin, criar uma base de dados vazia chamada `abd_lab_cd`.
2. No **Query Tool** dessa BD, abrir `sql/script_completo.sql` e correr tudo (F5).
3. Opcional: abrir `sql/07_dados_exemplo.sql` e correr. Cria estas contas:

   | Email | Palavra-passe | Cargo |
   | --- | --- | --- |
   | `admin@dentallab.local` | `Admin#2026` | Administrador |
   | `ana@dentallab.local` | `Admin#2026` | Colaborador |
   | `clinica.teste@dentallab.local` | `Clinica#2026` | Cliente |

## Utilizador da API (entrega)

Na entrega, no servidor da ESTGV, a API não usa o `postgres`: usa o `api_dentallab`, que só pode ler as vistas `vw_*` e executar as funções `fn_*` e os procedimentos `pr_*`.
Não consegue ler nem mudar as tabelas diretamente, nem criar, alterar ou apagar nada.

1. Criar a BD como acima (`script_completo.sql`, e os dados).
2. No **Query Tool** da BD, com o utilizador dono (ex.: `postgres`), correr `entrega/utilizador_api.sql`.
   As funções e os procedimentos passam a correr com as permissões do dono (`SECURITY DEFINER`), com o `search_path` fixo.
3. Dar a palavra-passe ao utilizador (no Query Tool; a palavra-passe não vai para o Git):
   ```sql
   ALTER ROLE api_dentallab PASSWORD 'a palavra-passe escolhida';
   ```
4. No `.env` da API: `DB_USER=api_dentallab` e `DB_PASSWORD=` essa palavra-passe.

Depois de cada ficheiro de `atualizacoes/`, corre-se outra vez o `entrega/utilizador_api.sql`: o `CREATE OR REPLACE` de uma função tira-lhe o `SECURITY DEFINER`.
Na BD do Supabase não se corre (lá a API continua com o utilizador do Supabase).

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
6. No PR, dizer que ficheiro de atualização os outros têm de correr. Na BD do Supabase, corre-se depois do merge na `main`.
