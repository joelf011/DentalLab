-- =====================================================================
-- Atualização 16 — a prova clínica não pára a produção, e o progresso da clínica pelas etapas
--   * fn_trg_etapa_trabalho_atualizar_ordem (trigger T7): se a ordem está "Em prova" e
--     uma etapa começa ou termina (sem ser a última), a ordem volta a "Em processamento".
--     Assim, depois da prova, as etapas seguintes assumem-se, iniciam-se e concluem-se
--     como as outras, sem ninguém ter de mudar o estado à mão.
--     A clínica recebe o aviso da mudança de estado, como nas outras (trigger T3).
--   * vw_ordem_trabalho ganha no fim etapas_concluidas e etapas_total (de todos os trabalhos
--     da ordem): a percentagem que a clínica vê passa a ser a das etapas feitas.
--
-- Para quem já tem a BD criada com o script_completo.sql anterior (no PC ou no Supabase),
-- depois das atualizações anteriores (até à 15). Uma BD nova, criada com o
-- script_completo.sql atual, já tem tudo.
-- Correr uma só vez, inteiro (no pgAdmin: Query Tool → F5; no Supabase: SQL Editor → Run).
-- =====================================================================

BEGIN;

-- 1. A prova clínica não pára a produção
CREATE OR REPLACE FUNCTION public.fn_trg_etapa_trabalho_atualizar_ordem()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_ordem_id bigint;
    v_estado   character varying;
    n          integer;
BEGIN
    SELECT o.id, e.designacao INTO v_ordem_id, v_estado
    FROM trabalho t
    JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id
    JOIN estado_ordem e   ON e.id = o.estado_ordem_id
    WHERE t.id = NEW.trabalho_id;

    -- uma etapa começou (na primeira, ou depois da prova)
    IF OLD.data_inicio IS NULL AND NEW.data_inicio IS NOT NULL
       AND v_estado IN ('Por iniciar', 'Em prova') THEN
        UPDATE ordem_trabalho
        SET estado_ordem_id = (SELECT id FROM estado_ordem WHERE designacao = 'Em processamento')
        WHERE id = v_ordem_id;
    END IF;

    -- uma etapa terminou: ainda há etapas por concluir nesta ordem?
    IF OLD.data_conclusao IS NULL AND NEW.data_conclusao IS NOT NULL THEN
        SELECT count(*) INTO n
        FROM etapa_trabalho et
        JOIN trabalho t ON t.id = et.trabalho_id
        WHERE t.ordem_trabalho_id = v_ordem_id
          AND t.eliminado_em IS NULL
          AND et.data_conclusao IS NULL;

        IF n = 0 THEN
            UPDATE ordem_trabalho
            SET estado_ordem_id = (SELECT id FROM estado_ordem WHERE designacao = 'Concluído')
            WHERE id = v_ordem_id;
        -- ainda há etapas: se estava na prova, a produção continua
        ELSIF v_estado = 'Em prova' THEN
            UPDATE ordem_trabalho
            SET estado_ordem_id = (SELECT id FROM estado_ordem WHERE designacao = 'Em processamento')
            WHERE id = v_ordem_id;
        END IF;
    END IF;

    RETURN NULL;
END;
$BODY$;

-- 2. O progresso da clínica: as etapas concluídas e o total de cada ordem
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

COMMIT;
