-- =====================================================================
-- Atualização 02 — o que o site e a app mostram passa a vir pronto das vistas,
-- e aviso a quem fica com uma etapa
--
-- Para quem já tem a BD criada com o script_completo.sql anterior (no PC ou no Supabase),
-- depois da atualização 01. Uma BD nova, criada com o script_completo.sql atual, já tem tudo.
-- Correr uma só vez, inteiro (no pgAdmin: Query Tool → F5; no Supabase: SQL Editor → Run).
-- Se der erro, não fica nada a meio (está tudo dentro de BEGIN ... COMMIT).
-- =====================================================================

BEGIN;

-- 1. vw_etapa_trabalho: a ordem de cada etapa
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

-- 2. vw_ordem_trabalho: referência, estado da clínica, prazo e trabalhos em JSON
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
                   'id', t.id, 'tipo_trabalho', t.tipo_trabalho, 'natureza', t.natureza,
                   'cor', t.cor, 'dentes', t.dentes) ORDER BY t.id), '[]'::jsonb)
        FROM vw_trabalho t
        WHERE t.ordem_trabalho_id = o.id) AS trabalhos
FROM ordem_trabalho o
JOIN cliente c          ON c.id = o.cliente_id
JOIN utilizador uc      ON uc.id = o.criado_por
LEFT JOIN utilizador ua ON ua.id = o.aceite_por
JOIN estado_ordem e     ON e.id = o.estado_ordem_id
-- o dia de hoje em Portugal (a BD pode estar noutro fuso horário, como no Supabase)
CROSS JOIN (SELECT (now() AT TIME ZONE 'Europe/Lisbon')::date AS hoje) h
WHERE o.eliminado_em IS NULL;

-- 3. vw_trabalho_producao (nova): o trabalho como o laboratório o vê, com as etapas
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

-- 4. vw_comentario: escrito pela clínica ou pelo laboratório
CREATE OR REPLACE VIEW vw_comentario AS
SELECT c.id, c.ordem_trabalho_id, c.trabalho_id,
       c.utilizador_id,
       u.nome      AS autor,
       ca.designacao AS cargo_autor,
       c.conteudo, c.data_criacao, c.data_edicao,
       -- no fim (acrescentado depois): escrito pela clínica (true) ou pelo laboratório (false)
       ca.designacao = 'Cliente' AS da_clinica
FROM comentario c
JOIN utilizador u ON u.id = c.utilizador_id
JOIN cargo ca     ON ca.id = u.cargo_id
WHERE c.eliminado_em IS NULL;

-- 5. O hash da palavra-passe pelo id da conta
CREATE OR REPLACE FUNCTION public.fn_utilizador_password_hash(
    p_utilizador_id bigint)
RETURNS character varying
LANGUAGE 'sql'
AS $BODY$
    SELECT password_hash FROM utilizador WHERE id = p_utilizador_id AND ativo;
$BODY$;

-- 6. Aviso a quem fica com uma etapa (trigger T10)
CREATE OR REPLACE FUNCTION public.fn_trg_etapa_trabalho_notificar_atribuicao()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_ordem bigint;
BEGIN
    -- quem fez a alteração (pr_definir_utilizador); se foi o próprio, não há aviso
    IF NEW.responsavel_id = NULLIF(current_setting('app.utilizador_id', TRUE), '')::bigint THEN
        RETURN NULL;
    END IF;

    SELECT ordem_trabalho_id INTO v_ordem FROM trabalho WHERE id = NEW.trabalho_id;

    INSERT INTO notificacao(utilizador_id, ordem_trabalho_id, trabalho_id, mensagem)
    VALUES (NEW.responsavel_id, v_ordem, NEW.trabalho_id,
            format('Ficou com a etapa "%s" do trabalho n.º %s (ordem n.º %s).',
                   NEW.nome, NEW.trabalho_id, v_ordem));

    RETURN NULL;
END;
$BODY$;

DROP TRIGGER IF EXISTS trg_etapa_trabalho_notificar_atribuicao ON etapa_trabalho;

CREATE TRIGGER trg_etapa_trabalho_notificar_atribuicao
    AFTER UPDATE OF responsavel_id ON etapa_trabalho
    FOR EACH ROW
    WHEN (NEW.responsavel_id IS NOT NULL AND NEW.responsavel_id IS DISTINCT FROM OLD.responsavel_id)
    EXECUTE FUNCTION fn_trg_etapa_trabalho_notificar_atribuicao();

COMMIT;
