-- =====================================================================
-- Atualização 04 — concluir etapa num só procedimento e carga dos colaboradores
--
-- Para quem já tem a BD criada com o script_completo.sql anterior (no PC ou no Supabase),
-- depois das atualizações 01, 02 e 03. Uma BD nova, criada com o script_completo.sql atual, já tem tudo.
-- Correr uma só vez, inteiro (no pgAdmin: Query Tool → F5; no Supabase: SQL Editor → Run).
-- Se der erro, não fica nada a meio (está tudo dentro de BEGIN ... COMMIT).
--
-- O que muda (igual ao 02_vistas.sql e ao 04_procedimentos.sql):
-- 1. vista nova vw_carga_colaborador (carga e disponibilidade de cada colaborador);
-- 2. o pr_concluir_etapa passa a receber também a atribuição da etapa seguinte e o destino
--    (avançar ou prova). Chamado só com os 2 primeiros parâmetros, faz o mesmo que antes.
-- =====================================================================

BEGIN;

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


-- O responsável dá a etapa por concluída. Só se concluem etapas já iniciadas.
-- Suporta atribuição da próxima etapa ('livre', 'eu', 'outro') e destino ('avancar', 'prova').
DROP PROCEDURE IF EXISTS public.pr_concluir_etapa(bigint, bigint);

CREATE OR REPLACE PROCEDURE public.pr_concluir_etapa(
    IN p_etapa_trabalho_id bigint,
    IN p_utilizador_id bigint,
    IN p_atribuicao character varying DEFAULT 'livre',
    IN p_colaborador_id bigint DEFAULT NULL,
    IN p_destino character varying DEFAULT 'avancar'
)
LANGUAGE plpgsql
AS $procedure$
DECLARE
    v_etapa etapa_trabalho%ROWTYPE;
    v_ordem_trabalho_id bigint;
    v_cargo_designacao character varying;
    v_seguinte_id bigint;
    v_novo_responsavel_id bigint;
BEGIN
    -- 1. Verificar se a etapa existe e obter o seu estado atual
    SELECT *
      INTO v_etapa
      FROM etapa_trabalho
     WHERE id = p_etapa_trabalho_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'A etapa de trabalho % não existe', p_etapa_trabalho_id
            USING ERRCODE = 'no_data_found';
    END IF;

    -- 2. Verificar se já foi iniciada e ainda não foi concluída
    IF v_etapa.data_inicio IS NULL THEN
        RAISE EXCEPTION 'A etapa "%" ainda não foi iniciada', v_etapa.nome
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    IF v_etapa.data_conclusao IS NOT NULL THEN
        RAISE EXCEPTION 'A etapa "%" já está concluída', v_etapa.nome
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    -- 3. Obter a ordem do trabalho e o cargo de quem está a concluir
    SELECT t.ordem_trabalho_id
      INTO v_ordem_trabalho_id
      FROM trabalho t
     WHERE t.id = v_etapa.trabalho_id;

    SELECT c.designacao
      INTO v_cargo_designacao
      FROM utilizador u
      LEFT JOIN cargo c ON c.id = u.cargo_id
     WHERE u.id = p_utilizador_id;

    -- 4. Só quem assumiu a etapa (ou um Administrador) a pode concluir
    IF COALESCE(v_cargo_designacao, '') <> 'Administrador'
       AND v_etapa.responsavel_id IS DISTINCT FROM p_utilizador_id THEN
        RAISE EXCEPTION 'Só quem assumiu a etapa a pode concluir'
            USING ERRCODE = '42501';
    END IF;

    -- 5. Validar parâmetros de atribuição e destino
    IF p_atribuicao IS NULL OR p_atribuicao NOT IN ('livre', 'eu', 'outro') THEN
        RAISE EXCEPTION 'Atribuição inválida: %', COALESCE(p_atribuicao, 'NULL')
            USING ERRCODE = '22023';
    END IF;

    IF p_atribuicao = 'outro' AND p_colaborador_id IS NULL THEN
        RAISE EXCEPTION 'Indique o colaborador_id de quem fica com a etapa seguinte'
            USING ERRCODE = '22023';
    END IF;

    IF p_destino IS NULL OR p_destino NOT IN ('avancar', 'prova') THEN
        RAISE EXCEPTION 'Destino inválido: %', COALESCE(p_destino, 'NULL')
            USING ERRCODE = '22023';
    END IF;

    -- 6. Definir utilizador da sessão para auditoria/triggers e concluir etapa atual
    CALL pr_definir_utilizador(p_utilizador_id);

    PERFORM fn_etapa_trabalho_crud(
        p_operacao       => 'UPDATE',
        p_id             => p_etapa_trabalho_id,
        p_data_conclusao => now()
    );

    -- 7. Se não ficar 'livre', atribuir a próxima etapa por concluir do mesmo trabalho
    IF p_atribuicao <> 'livre' THEN
        SELECT id
          INTO v_seguinte_id
          FROM etapa_trabalho
         WHERE trabalho_id = v_etapa.trabalho_id
           AND ordem > v_etapa.ordem
           AND data_conclusao IS NULL
         ORDER BY ordem ASC
         LIMIT 1;

        IF v_seguinte_id IS NOT NULL THEN
            v_novo_responsavel_id := CASE
                WHEN p_atribuicao = 'eu' THEN p_utilizador_id
                ELSE p_colaborador_id
            END;

            -- fn_etapa_trabalho_crud confirma que o responsável é do laboratório e está ativo
            PERFORM fn_etapa_trabalho_crud(
                p_operacao       => 'UPDATE',
                p_id             => v_seguinte_id,
                p_responsavel_id => v_novo_responsavel_id
            );
        END IF;
    END IF;

    -- 8. Se o destino for 'prova', mudar o estado da ordem para 'Em prova'
    IF p_destino = 'prova' THEN
        CALL pr_mudar_estado_ordem(v_ordem_trabalho_id, p_utilizador_id, 'Em prova');
    END IF;
END;
$procedure$;

COMMIT;
