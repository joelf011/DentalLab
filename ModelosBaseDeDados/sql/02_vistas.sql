-- =====================================================================
-- ABD — Lab CD (DentalLab) — 02. Vistas
-- Origem: modelofisico.sql (vw_trabalho_etapa_atual) e pasta crud/ (restantes)
-- Correr depois de 01_tabelas.sql.
-- =====================================================================

-- (origem: modelofisico.sql)
-- Etapa em que cada trabalho se encontra (primeira por concluir)
CREATE OR REPLACE VIEW vw_trabalho_etapa_atual AS
SELECT DISTINCT ON (et.trabalho_id)
       et.trabalho_id,
       et.id AS etapa_trabalho_id,
       et.nome,
       et.ordem,
       et.responsavel_id,
       et.data_inicio
FROM etapa_trabalho et
WHERE et.data_conclusao IS NULL
ORDER BY et.trabalho_id, et.ordem;


-- (origem: crud/crud_cargo_utilizador.sql)
-- cargo

CREATE OR REPLACE VIEW vw_cargo AS
SELECT c.id, c.designacao
FROM cargo c;


-- (origem: crud/crud_cargo_utilizador.sql)
-- utilizador

-- Não mostra o password_hash.
-- cargo_id, cliente_id e ausente estão no fim porque foram acrescentados depois
-- (o CREATE OR REPLACE VIEW só aceita colunas novas no fim).
CREATE OR REPLACE VIEW vw_utilizador AS
SELECT u.id, u.nome, u.email,
       c.designacao AS cargo,
       cl.nome      AS cliente,
       u.password_temporaria, u.ativo,
       u.aprovado_por, u.data_aprovacao, u.criado_em,
       u.cargo_id, u.cliente_id,
       u.ausente
FROM utilizador u
JOIN cargo c         ON c.id = u.cargo_id
LEFT JOIN cliente cl ON cl.id = u.cliente_id;


-- (origem: crud/crud_cliente_etapa_trabalho.sql)
-- cliente

CREATE OR REPLACE VIEW vw_cliente AS
SELECT c.id, c.nome, c.nif, c.morada_faturacao, c.email, c.telefone, c.ativo, c.criado_em,
       -- no fim (acrescentados depois), para o ecrã Clientes do backoffice:
       -- o estado (Suspenso, A aguardar validação ou Ativo) e os trabalhos das ordens por acabar
       CASE
           WHEN NOT c.ativo THEN 'Suspenso'
           WHEN EXISTS (SELECT 1 FROM utilizador u
                        WHERE u.cliente_id = c.id AND u.ativo AND u.data_aprovacao IS NULL)
               THEN 'A aguardar validação'
           ELSE 'Ativo'
       END AS estado,
       (SELECT count(*)
        FROM trabalho t
        JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id
        JOIN estado_ordem e   ON e.id = o.estado_ordem_id
        WHERE o.cliente_id = c.id
          AND o.eliminado_em IS NULL AND t.eliminado_em IS NULL
          AND e.designacao NOT IN ('Concluído', 'Entregue', 'Rejeitado')) AS trabalhos_ativos
FROM cliente c;


-- (origem: crud/crud_cliente_etapa_trabalho.sql)
-- etapa_trabalho

CREATE OR REPLACE VIEW vw_etapa_trabalho AS
SELECT et.id, et.trabalho_id, et.nome, et.ordem,
       u.nome AS responsavel,
       et.data_inicio, et.data_conclusao,
       CASE WHEN et.data_conclusao IS NOT NULL THEN 'Concluída'
            WHEN et.data_inicio IS NOT NULL    THEN 'Em curso'
            ELSE 'Por iniciar'
       END AS estado,
       -- no fim (acrescentados depois): a API confirma quem é o responsável da etapa,
       -- e a ordem (para a mudar para "Em prova" ao concluir)
       et.responsavel_id,
       t.ordem_trabalho_id
FROM etapa_trabalho et
JOIN trabalho t        ON t.id = et.trabalho_id
LEFT JOIN utilizador u ON u.id = et.responsavel_id
WHERE t.eliminado_em IS NULL;


-- (origem: crud/crud_alteracao_cliente.sql)
-- Mostra cada pedido ao lado dos dados atuais da clínica, para o Administrador comparar.
CREATE OR REPLACE VIEW vw_alteracao_cliente AS
SELECT a.id, a.cliente_id,
       up.nome AS pedido_por,
       a.data_pedido,
       -- dados atuais
       c.nome             AS nome_atual,
       c.morada_faturacao AS morada_faturacao_atual,
       c.email            AS email_atual,
       c.telefone         AS telefone_atual,
       -- dados pedidos (NULL = não muda)
       a.nome, a.morada_faturacao, a.email, a.telefone,
       -- decisão
       a.estado,
       ud.nome AS decidido_por,
       a.data_decisao, a.motivo_rejeicao
FROM alteracao_cliente a
JOIN cliente c          ON c.id = a.cliente_id
JOIN utilizador up      ON up.id = a.pedido_por
LEFT JOIN utilizador ud ON ud.id = a.decidido_por;


-- (origem: crud/crud_estado_ordem_ordem_trabalho.sql)
-- estado_ordem

CREATE OR REPLACE VIEW vw_estado_ordem AS
SELECT e.id, e.designacao
FROM estado_ordem e;


-- (origem: crud/crud_tipo_trabalho_trabalho.sql)
-- trabalho

-- Mostra os dentes (trabalho_dente) e a etapa atual (vista vw_trabalho_etapa_atual
-- do modelo físico). Não mostra trabalhos eliminados.
-- A natureza (física ou digital) é a da ordem: todos os trabalhos de uma ordem têm a mesma.
CREATE OR REPLACE VIEW vw_trabalho AS
SELECT t.id, t.ordem_trabalho_id,
       tt.nome AS tipo_trabalho,
       o.natureza, t.cor,
       ARRAY(SELECT d.numero_fdi FROM trabalho_dente d
             WHERE d.trabalho_id = t.id ORDER BY d.numero_fdi) AS dentes,
       ea.nome AS etapa_atual
FROM trabalho t
JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id
JOIN tipo_trabalho tt ON tt.id = t.tipo_trabalho_id
LEFT JOIN vw_trabalho_etapa_atual ea ON ea.trabalho_id = t.id
WHERE t.eliminado_em IS NULL;


-- (origem: crud/crud_estado_ordem_ordem_trabalho.sql)
-- ordem_trabalho

-- Não mostra as ordens eliminadas.
-- No fim (acrescentadas depois), o que o site e a app mostram e assim não têm de calcular:
--   referencia       o número da ordem que se mostra: LCD-<ano>-<número com 4 algarismos>
--   estado_cliente   o estado resumido que a clínica vê: Iniciar, Processamento, Concluído (ou Rejeitado)
--   dias_para_prazo  dias que faltam até ao prazo de entrega (negativo: atrasada), pelo dia de Portugal
--   situacao_prazo   Atrasado, Urgente (até 2 dias), Próximo (até 7 dias) ou No prazo;
--                    NULL quando ainda não tem prazo ou já acabou
--   trabalhos        os trabalhos da ordem, em JSON, sem a etapa de produção (é interna do laboratório)
--   natureza         a encomenda é FISICO ou DIGITAL
CREATE OR REPLACE VIEW vw_ordem_trabalho AS
SELECT o.id,
       c.nome  AS cliente,
       uc.nome AS criado_por,
       ua.nome AS aceite_por,
       e.designacao AS estado,
       o.nome_medico_responsavel, o.nome_paciente, o.sexo_paciente, o.idade_paciente,
       o.data_proxima_consulta, o.observacoes, o.prazo_entrega,
       o.data_criacao, o.data_aceitacao, o.data_inicio, o.data_conclusao, o.data_entrega,
       o.motivo_espera, o.motivo_rejeicao,
       -- ids no fim (acrescentados depois): a API filtra as ordens de cada clínica e pelo estado
       o.cliente_id, o.estado_ordem_id,
       format('LCD-%s-%s', extract(year FROM o.data_criacao AT TIME ZONE 'Europe/Lisbon'),
              lpad(o.id::text, 4, '0')) AS referencia,
       CASE
           WHEN e.designacao IN ('Em avaliação', 'Por iniciar')                  THEN 'Iniciar'
           WHEN e.designacao IN ('Em processamento', 'Em espera', 'Em prova') THEN 'Processamento'
           WHEN e.designacao IN ('Concluído', 'Entregue')                     THEN 'Concluído'
           ELSE e.designacao
       END AS estado_cliente,
       o.prazo_entrega - h.hoje AS dias_para_prazo,
       CASE
           WHEN o.prazo_entrega IS NULL
                OR e.designacao IN ('Concluído', 'Entregue', 'Rejeitado') THEN NULL
           WHEN o.prazo_entrega < h.hoje      THEN 'Atrasado'
           WHEN o.prazo_entrega - h.hoje <= 2 THEN 'Urgente'
           WHEN o.prazo_entrega - h.hoje <= 7 THEN 'Próximo'
           ELSE 'No prazo'
       END AS situacao_prazo,
       (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                   'id', t.id, 'tipo_trabalho', t.tipo_trabalho,
                   'cor', t.cor, 'dentes', t.dentes) ORDER BY t.id), '[]'::jsonb)
        FROM vw_trabalho t
        WHERE t.ordem_trabalho_id = o.id) AS trabalhos,
       o.natureza,
       -- o progresso que a clínica vê: as etapas concluídas e o total, somando todos os trabalhos
       -- da ordem (só os números; as etapas em si são internas do laboratório)
       (SELECT count(*) FILTER (WHERE et.data_conclusao IS NOT NULL)
        FROM etapa_trabalho et
        JOIN trabalho t ON t.id = et.trabalho_id
        WHERE t.ordem_trabalho_id = o.id AND t.eliminado_em IS NULL)::integer AS etapas_concluidas,
       (SELECT count(*)
        FROM etapa_trabalho et
        JOIN trabalho t ON t.id = et.trabalho_id
        WHERE t.ordem_trabalho_id = o.id AND t.eliminado_em IS NULL)::integer AS etapas_total
FROM ordem_trabalho o
JOIN cliente c          ON c.id = o.cliente_id
JOIN utilizador uc      ON uc.id = o.criado_por
LEFT JOIN utilizador ua ON ua.id = o.aceite_por
JOIN estado_ordem e     ON e.id = o.estado_ordem_id
-- o dia de hoje em Portugal (a BD pode estar noutro fuso horário, como no Supabase)
CROSS JOIN (SELECT (now() AT TIME ZONE 'Europe/Lisbon')::date AS hoje) h
WHERE o.eliminado_em IS NULL;

-- Resumo das ordens para o painel (Dashboard) do site: devolve sempre uma linha.
CREATE OR REPLACE VIEW vw_resumo_ordens AS
SELECT
    count(*) FILTER (WHERE o.estado = 'Em avaliação') AS por_receber,
    count(*) FILTER (WHERE o.estado IN ('Por iniciar', 'Em processamento', 'Em prova')) AS em_producao,
    count(*) FILTER (WHERE o.estado = 'Em espera') AS em_espera,
    count(*) FILTER (
        WHERE o.estado IN ('Concluído', 'Entregue')
          AND date_trunc('month', o.data_conclusao AT TIME ZONE 'Europe/Lisbon')
            = date_trunc('month', now() AT TIME ZONE 'Europe/Lisbon')
    ) AS concluidas_mes,
    count(*) FILTER (
        WHERE o.estado NOT IN ('Concluído', 'Entregue', 'Rejeitado')
          AND o.dias_para_prazo BETWEEN 0 AND 3
    ) AS perto_prazo,
    count(*) FILTER (
        WHERE o.estado NOT IN ('Concluído', 'Entregue', 'Rejeitado')
          AND o.dias_para_prazo < 0
    ) AS atrasadas
FROM vw_ordem_trabalho o;

-- Um trabalho como o laboratório o vê (GET /trabalhos): o trabalho, os dados da sua ordem,
-- quem tem a etapa atual e todas as etapas, pela ordem, em JSON.
-- ordem_aberta: a ordem ainda não acabou (não está Concluída, Entregue nem Rejeitada).
CREATE OR REPLACE VIEW vw_trabalho_producao AS
SELECT t.id, t.ordem_trabalho_id, t.tipo_trabalho, t.natureza, t.cor, t.dentes, t.etapa_atual,
       o.cliente, o.nome_paciente, o.estado AS estado_ordem, o.prazo_entrega,
       o.cliente_id, o.nome_medico_responsavel, o.sexo_paciente, o.idade_paciente,
       o.data_proxima_consulta, o.observacoes, o.criado_por, o.data_criacao,
       o.referencia, o.dias_para_prazo, o.situacao_prazo,
       o.estado NOT IN ('Concluído', 'Entregue', 'Rejeitado') AS ordem_aberta,
       ea.responsavel_id AS responsavel_atual_id,
       u.nome            AS responsavel_atual,
       (SELECT COALESCE(jsonb_agg(to_jsonb(et) ORDER BY et.ordem), '[]'::jsonb)
        FROM vw_etapa_trabalho et
        WHERE et.trabalho_id = t.id) AS etapas
FROM vw_trabalho t
JOIN vw_ordem_trabalho o             ON o.id = t.ordem_trabalho_id
LEFT JOIN vw_trabalho_etapa_atual ea ON ea.trabalho_id = t.id
LEFT JOIN utilizador u               ON u.id = ea.responsavel_id;


-- (origem: crud/crud_tipo_trabalho_trabalho.sql)
-- tipo_trabalho

CREATE OR REPLACE VIEW vw_tipo_trabalho AS
SELECT t.id, t.nome, t.descricao, t.ativo
FROM tipo_trabalho t;


-- (origem: crud/crud_etapa.sql)
-- etapa (catálogo das etapas de produção)

CREATE OR REPLACE VIEW vw_etapa AS
SELECT e.id, e.nome, e.descricao, e.ativa
FROM etapa e;


-- (origem: crud/crud_etapa_tipo_trabalho.sql)
-- Etapas configuradas para cada tipo de trabalho, pela ordem.

CREATE OR REPLACE VIEW vw_etapa_tipo_trabalho AS
SELECT ett.tipo_trabalho_id, ett.ordem, ett.etapa_id, e.nome
FROM etapa_tipo_trabalho ett
JOIN etapa e ON e.id = ett.etapa_id
ORDER BY ett.tipo_trabalho_id, ett.ordem;

-- ---------------------------------------------------------------------
-- Comunicação: comentários, notificações e ficheiros
-- ---------------------------------------------------------------------

-- comentario
-- Um comentário pertence a uma ordem (a clínica vê-o) ou a um trabalho (nota interna do laboratório).
-- Não mostra os comentários eliminados.
CREATE OR REPLACE VIEW vw_comentario AS
SELECT c.id, c.ordem_trabalho_id, c.trabalho_id,
       c.utilizador_id,
       u.nome      AS autor,
       ca.designacao AS cargo_autor,
       c.conteudo, c.data_criacao, c.data_edicao,
       -- no fim (acrescentado depois): escrito pela clínica (true) ou pelo laboratório (false)
       ca.designacao = 'Cliente' AS da_clinica,
       -- no fim (atualização 14): nota de transição de uma etapa (id e nome da etapa concluída)
       c.etapa_trabalho_id,
       et.nome AS etapa
FROM comentario c
JOIN utilizador u ON u.id = c.utilizador_id
JOIN cargo ca     ON ca.id = u.cargo_id
LEFT JOIN etapa_trabalho et ON et.id = c.etapa_trabalho_id
WHERE c.eliminado_em IS NULL;


-- notificacao
CREATE OR REPLACE VIEW vw_notificacao AS
SELECT n.id, n.utilizador_id, n.ordem_trabalho_id, n.trabalho_id,
       n.mensagem, n.data_criacao, n.data_leitura,
       n.data_leitura IS NOT NULL AS lida
FROM notificacao n;


-- tipo_ficheiro (STL, Fotografia, Documento, Outro)
CREATE OR REPLACE VIEW vw_tipo_ficheiro AS
SELECT t.id, t.designacao
FROM tipo_ficheiro t;


-- ficheiro
-- localizacao é onde o ficheiro está guardado no servidor da API (só a API a usa).
-- Não mostra os ficheiros eliminados.
CREATE OR REPLACE VIEW vw_ficheiro AS
SELECT f.id, f.ordem_trabalho_id, f.trabalho_id,
       tf.designacao AS tipo,
       f.nome, f.localizacao,
       f.carregado_por AS carregado_por_id,
       u.nome AS carregado_por,
       f.data_carregamento,
       -- no fim (atualização 15): a nota de que o ficheiro é anexo (NULL: ficheiro solto)
       f.comentario_id
FROM ficheiro f
JOIN tipo_ficheiro tf ON tf.id = f.tipo_ficheiro_id
JOIN utilizador u     ON u.id = f.carregado_por
WHERE f.eliminado_em IS NULL;


-- ---------------------------------------------------------------------
-- Registo de Atividades (auditoria)
-- ---------------------------------------------------------------------

-- Cada linha de registo_auditoria (preenchida pelo trigger fn_trg_auditoria), com quem fez a alteração
-- e uma descrição em português. As ações mais comuns têm uma descrição própria; as outras ficam com uma
-- descrição geral ("Alterou a clínica n.º 3"). Os valores antes e depois ficam para ver o pormenor.
-- tipo_acao (no fim, acrescentada depois) agrupa as alterações para o filtro "Ação" do site:
-- Criação, Atualização, Eliminação, Estado (a ordem mudou de estado, ou uma etapa começou ou acabou)
-- e Reabertura (uma ordem concluída ou entregue voltou à produção).
CREATE OR REPLACE VIEW vw_registo_auditoria AS
SELECT a.id, a.data_hora, a.utilizador_id,
       u.nome       AS autor,
       c.designacao AS cargo_autor,
       a.acao, a.entidade_afetada, a.id_entidade_afetada,
       CASE
           -- ordens: criada, e cada mudança de estado
           WHEN a.entidade_afetada = 'ordem_trabalho' AND a.acao = 'INSERT'
               THEN format('Criou a ordem n.º %s', a.id_entidade_afetada)
           WHEN a.entidade_afetada = 'ordem_trabalho' AND a.acao = 'UPDATE'
                AND ea.id IS DISTINCT FROM ep.id
               THEN format('A ordem n.º %s passou de "%s" para "%s"', a.id_entidade_afetada, ea.designacao, ep.designacao)

           -- etapas de produção: concluída, começada, atribuída
           WHEN a.entidade_afetada = 'etapa_trabalho' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'data_conclusao' IS NULL
                AND a.valores_posteriores ->> 'data_conclusao' IS NOT NULL
               THEN format('Concluiu a etapa "%s" do trabalho n.º %s',
                           a.valores_posteriores ->> 'nome', a.valores_posteriores ->> 'trabalho_id')
           WHEN a.entidade_afetada = 'etapa_trabalho' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'data_inicio' IS NULL
                AND a.valores_posteriores ->> 'data_inicio' IS NOT NULL
               THEN format('Começou a etapa "%s" do trabalho n.º %s',
                           a.valores_posteriores ->> 'nome', a.valores_posteriores ->> 'trabalho_id')
           WHEN a.entidade_afetada = 'etapa_trabalho' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'responsavel_id' IS DISTINCT FROM a.valores_posteriores ->> 'responsavel_id'
               THEN format('Atribuiu a etapa "%s" do trabalho n.º %s a %s',
                           a.valores_posteriores ->> 'nome', a.valores_posteriores ->> 'trabalho_id', ur.nome)

           -- contas
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'INSERT'
               THEN format('Criou a conta de %s', a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'UPDATE'
                AND a.valores_posteriores ? 'password_alterada'
               THEN format('Mudou a palavra-passe de %s', a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'data_aprovacao' IS NULL
                AND a.valores_posteriores ->> 'data_aprovacao' IS NOT NULL
               THEN format('Aprovou a conta de %s', a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'ativo' <> a.valores_posteriores ->> 'ativo'
               THEN format('%s a conta de %s',
                           CASE WHEN (a.valores_posteriores ->> 'ativo')::boolean THEN 'Reativou' ELSE 'Desativou' END,
                           a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'ausente' <> a.valores_posteriores ->> 'ausente'
               THEN format('Marcou %s como %s', a.valores_posteriores ->> 'nome',
                           CASE WHEN (a.valores_posteriores ->> 'ausente')::boolean THEN 'ausente' ELSE 'disponível' END)

           -- clínicas
           WHEN a.entidade_afetada = 'cliente' AND a.acao = 'INSERT'
               THEN format('Criou a clínica %s', a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'cliente' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'ativo' <> a.valores_posteriores ->> 'ativo'
               THEN format('%s a clínica %s',
                           CASE WHEN (a.valores_posteriores ->> 'ativo')::boolean THEN 'Reativou' ELSE 'Suspendeu' END,
                           a.valores_posteriores ->> 'nome')

           -- ficheiros
           WHEN a.entidade_afetada = 'ficheiro' AND a.acao = 'INSERT'
               THEN format('Enviou o ficheiro "%s"', a.valores_posteriores ->> 'nome')

           -- os dados do laboratório (há um só registo, criado na instalação)
           WHEN a.entidade_afetada = 'laboratorio'
               THEN CASE a.acao WHEN 'INSERT' THEN 'Criou os dados do laboratório'
                                ELSE 'Alterou os dados do laboratório' END

           -- as outras alterações: descrição geral
           ELSE format('%s %s n.º %s',
                       CASE a.acao WHEN 'INSERT' THEN 'Criou' WHEN 'UPDATE' THEN 'Alterou' ELSE 'Apagou' END,
                       CASE a.entidade_afetada
                           WHEN 'ordem_trabalho'    THEN 'a ordem'
                           WHEN 'trabalho'          THEN 'o trabalho'
                           WHEN 'etapa_trabalho'    THEN 'a etapa'
                           WHEN 'cliente'           THEN 'a clínica'
                           WHEN 'utilizador'        THEN 'a conta'
                           WHEN 'cargo'             THEN 'o cargo'
                           WHEN 'tipo_trabalho'     THEN 'o tipo de trabalho'
                           WHEN 'estado_ordem'      THEN 'o estado'
                           WHEN 'alteracao_cliente' THEN 'o pedido de alteração'
                           WHEN 'ficheiro'          THEN 'o ficheiro'
                           ELSE a.entidade_afetada
                       END,
                       a.id_entidade_afetada)
       END AS descricao,
       a.valores_anteriores, a.valores_posteriores,
       CASE
           WHEN a.entidade_afetada = 'ordem_trabalho' AND a.acao = 'UPDATE'
                AND ea.designacao IN ('Concluído', 'Entregue')
                AND ep.designacao NOT IN ('Concluído', 'Entregue', 'Rejeitado')
               THEN 'Reabertura'
           WHEN a.entidade_afetada = 'ordem_trabalho' AND a.acao = 'UPDATE'
                AND ea.id IS DISTINCT FROM ep.id
               THEN 'Estado'
           WHEN a.entidade_afetada = 'etapa_trabalho' AND a.acao = 'UPDATE'
                AND (a.valores_anteriores ->> 'data_inicio' IS DISTINCT FROM a.valores_posteriores ->> 'data_inicio'
                     OR a.valores_anteriores ->> 'data_conclusao' IS DISTINCT FROM a.valores_posteriores ->> 'data_conclusao')
               THEN 'Estado'
           WHEN a.acao = 'INSERT' THEN 'Criação'
           WHEN a.acao = 'DELETE' THEN 'Eliminação'
           ELSE 'Atualização'
       END AS tipo_acao
FROM registo_auditoria a
LEFT JOIN utilizador u    ON u.id = a.utilizador_id
LEFT JOIN cargo c         ON c.id = u.cargo_id
-- estados da ordem antes e depois (para "passou de ... para ...")
LEFT JOIN estado_ordem ea ON ea.id = (a.valores_anteriores ->> 'estado_ordem_id')::bigint
LEFT JOIN estado_ordem ep ON ep.id = (a.valores_posteriores ->> 'estado_ordem_id')::bigint
-- responsável de uma etapa (para "atribuiu ... a ...")
LEFT JOIN utilizador ur   ON ur.id = (a.valores_posteriores ->> 'responsavel_id')::bigint;



-- Carga de trabalho e disponibilidade de cada colaborador ativo do laboratório
-- (exclui clientes e contas inativas). Mostra etapas em curso, trabalhos distintos
-- com etapas por concluir, etapas concluídas no mês atual (hora de Portugal) e o
-- estado ("Ausente", "Ocupado" ou "Disponível").
CREATE OR REPLACE VIEW vw_carga_colaborador AS
SELECT
    u.id AS colaborador_id,
    u.nome,
    c.designacao AS cargo,
    COALESCE(et_agg.etapas_em_curso, 0) AS etapas_em_curso,
    COALESCE(et_agg.trabalhos_por_acabar, 0) AS trabalhos_por_acabar,
    COALESCE(et_agg.etapas_concluidas_mes, 0) AS etapas_concluidas_mes,
    CASE
        WHEN COALESCE(u.ausente, false) THEN 'Ausente'
        WHEN COALESCE(et_agg.etapas_em_curso, 0) > 0 THEN 'Ocupado'
        ELSE 'Disponível'
    END AS estado
FROM utilizador u
LEFT JOIN cargo c
    ON c.id = u.cargo_id
LEFT JOIN LATERAL (
    SELECT
        COUNT(*) FILTER (
            WHERE et.data_inicio IS NOT NULL
              AND et.data_conclusao IS NULL
        )::integer AS etapas_em_curso,
        COUNT(DISTINCT et.trabalho_id) FILTER (
            WHERE et.data_conclusao IS NULL
              AND t.eliminado_em IS NULL
        )::integer AS trabalhos_por_acabar,
        COUNT(*) FILTER (
            WHERE et.data_conclusao IS NOT NULL
              AND (et.data_conclusao AT TIME ZONE 'Europe/Lisbon') >= date_trunc('month', now() AT TIME ZONE 'Europe/Lisbon')
              AND (et.data_conclusao AT TIME ZONE 'Europe/Lisbon') < (date_trunc('month', now() AT TIME ZONE 'Europe/Lisbon') + interval '1 month')
        )::integer AS etapas_concluidas_mes
    FROM etapa_trabalho et
    LEFT JOIN trabalho t
        ON t.id = et.trabalho_id
    WHERE et.responsavel_id = u.id
) et_agg ON true
WHERE COALESCE(u.ativo, true) = true
  AND u.cliente_id IS NULL
ORDER BY u.nome;


-- Dados do laboratório (uma só linha)
CREATE OR REPLACE VIEW vw_laboratorio AS
SELECT id, nome, nif, morada, telefone, email, apresentacao
FROM laboratorio;
