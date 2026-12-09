-- =====================================================================
-- Atualização 05 — transições de estado da ordem e reabrir um trabalho concluído
--   * pr_mudar_estado_ordem: só deixa as mudanças de estado que fazem sentido (erro 409 nas outras);
--   * pr_reabrir_trabalho (novo): reabre um trabalho de uma ordem concluída ou entregue.
--
-- Para quem já tem a BD criada com o script_completo.sql anterior (no PC ou no Supabase),
-- depois das atualizações anteriores. Uma BD nova, criada com o script_completo.sql atual, já tem tudo.
-- Correr uma só vez, inteiro (no pgAdmin: Query Tool → F5; no Supabase: SQL Editor → Run).
-- =====================================================================

BEGIN;

-- Muda o estado de uma ordem, indicando o estado pelo nome (ex.: 'Em espera').
-- O motivo é obrigatório nos estados "Em espera" e "Rejeitado".
-- As datas (início, conclusão, entrega) e a notificação à clínica são tratadas
-- pelos triggers da tabela ordem_trabalho.
CREATE OR REPLACE PROCEDURE public.pr_mudar_estado_ordem(
    p_ordem_id      bigint,
    p_utilizador_id bigint,
    p_estado        character varying,
    p_motivo        text DEFAULT NULL)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_estado_id    bigint;
    v_estado_atual character varying;
    v_valido       boolean;
BEGIN
    SELECT id INTO v_estado_id FROM estado_ordem WHERE designacao = p_estado;
    IF v_estado_id IS NULL THEN
        RAISE EXCEPTION 'O estado "%" não existe', p_estado;
    END IF;

    SELECT e.designacao INTO v_estado_atual
    FROM ordem_trabalho o
    JOIN estado_ordem e ON e.id = o.estado_ordem_id
    WHERE o.id = p_ordem_id AND o.eliminado_em IS NULL;

    IF v_estado_atual IS NULL THEN
        RAISE EXCEPTION 'A ordem de trabalho % não existe', p_ordem_id
            USING ERRCODE = 'no_data_found';
    END IF;

    -- só as mudanças que fazem sentido; "Por iniciar" vem do pr_aceitar_ordem
    -- e as mudanças automáticas das etapas são feitas pelos triggers (UPDATE direto)
    v_valido := CASE v_estado_atual
        WHEN 'Em avaliação'     THEN p_estado = 'Rejeitado'
        WHEN 'Por iniciar'      THEN p_estado IN ('Em processamento', 'Em espera')
        WHEN 'Em processamento' THEN p_estado IN ('Em espera', 'Em prova', 'Concluído')
        WHEN 'Em espera'        THEN p_estado IN ('Por iniciar', 'Em processamento')
        WHEN 'Em prova'         THEN p_estado = 'Em processamento'
        WHEN 'Concluído'        THEN p_estado = 'Entregue'
        ELSE FALSE
    END;

    IF NOT v_valido THEN
        RAISE EXCEPTION 'Não é possível mudar a ordem de "%" para "%"', v_estado_atual, p_estado
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    IF p_estado IN ('Em espera', 'Rejeitado') AND (p_motivo IS NULL OR trim(p_motivo) = '') THEN
        RAISE EXCEPTION 'Tem de indicar o motivo para o estado "%"', p_estado;
    END IF;

    CALL pr_definir_utilizador(p_utilizador_id);

    -- a fn_ordem_trabalho_crud confirma que a ordem existe e não foi eliminada
    PERFORM fn_ordem_trabalho_crud(
        p_operacao        => 'UPDATE',
        p_id              => p_ordem_id,
        p_estado_ordem_id => v_estado_id,
        p_motivo_espera   => CASE WHEN p_estado = 'Em espera' THEN p_motivo END,
        p_motivo_rejeicao => CASE WHEN p_estado = 'Rejeitado' THEN p_motivo END);
END;
$BODY$;


-- Reabre um trabalho cuja ordem já está "Concluído" ou "Entregue" (ex.: a clínica
-- devolveu-o para corrigir). Tudo numa só transação:
--   * a ordem volta a "Em processamento", com o prazo novo, e perde as datas de
--     conclusão e de entrega (voltam a ser preenchidas quando acabar outra vez);
--   * cada etapa de p_etapas (ids de etapa_trabalho deste trabalho) repete-se:
--     é criada uma etapa nova no fim do trabalho, por iniciar, com o mesmo nome;
--   * o motivo fica como nota interna do trabalho.
-- Quando as etapas novas forem concluídas, o trigger trg_etapa_trabalho_atualizar_ordem
-- passa a ordem outra vez para "Concluído".
CREATE OR REPLACE PROCEDURE public.pr_reabrir_trabalho(
    p_trabalho_id   bigint,
    p_utilizador_id bigint,
    p_motivo        text,
    p_prazo_entrega date,
    p_etapas        bigint[])
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_ordem_id bigint;
    v_estado   character varying;
    v_etapa    etapa_trabalho%ROWTYPE;
    i          integer;
    n          integer;
BEGIN
    SELECT o.id, e.designacao INTO v_ordem_id, v_estado
    FROM trabalho t
    JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id AND o.eliminado_em IS NULL
    JOIN estado_ordem e   ON e.id = o.estado_ordem_id
    WHERE t.id = p_trabalho_id AND t.eliminado_em IS NULL
    FOR UPDATE OF o;

    IF v_ordem_id IS NULL THEN
        RAISE EXCEPTION 'O trabalho % não existe', p_trabalho_id
            USING ERRCODE = 'no_data_found';
    END IF;
    IF v_estado NOT IN ('Concluído', 'Entregue') THEN
        RAISE EXCEPTION 'Só se reabrem trabalhos de ordens concluídas ou entregues (esta está "%")', v_estado
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    SELECT count(*) INTO n FROM utilizador
    WHERE id = p_utilizador_id AND ativo AND cliente_id IS NULL;
    IF n = 0 THEN
        RAISE EXCEPTION 'O trabalho só pode ser reaberto por um utilizador ativo do laboratório';
    END IF;

    IF p_motivo IS NULL OR trim(p_motivo) = '' THEN
        RAISE EXCEPTION 'Tem de indicar o motivo da reabertura';
    END IF;
    IF p_prazo_entrega IS NULL OR p_prazo_entrega < current_date THEN
        RAISE EXCEPTION 'Tem de indicar um prazo de entrega a partir de hoje';
    END IF;
    IF p_etapas IS NULL OR array_length(p_etapas, 1) IS NULL THEN
        RAISE EXCEPTION 'Tem de indicar pelo menos uma etapa a repetir';
    END IF;

    CALL pr_definir_utilizador(p_utilizador_id);

    -- a ordem volta a produção com o prazo novo
    PERFORM fn_ordem_trabalho_crud(
        p_operacao        => 'UPDATE',
        p_id              => v_ordem_id,
        p_estado_ordem_id => (SELECT id FROM estado_ordem WHERE designacao = 'Em processamento'),
        p_prazo_entrega   => p_prazo_entrega);

    -- a fn_ordem_trabalho_crud não apaga datas (NULL quer dizer "fica como está")
    UPDATE ordem_trabalho
    SET data_conclusao = NULL,
        data_entrega   = NULL
    WHERE id = v_ordem_id;

    -- as etapas a repetir, pela ordem em que vêm na lista
    FOR i IN 1..array_length(p_etapas, 1) LOOP
        SELECT * INTO v_etapa FROM etapa_trabalho
        WHERE id = p_etapas[i] AND trabalho_id = p_trabalho_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'A etapa % não pertence ao trabalho %', p_etapas[i], p_trabalho_id;
        END IF;

        -- sem p_ordem, a fn_etapa_trabalho_crud põe a etapa a seguir à última
        PERFORM fn_etapa_trabalho_crud(
            p_operacao    => 'CREATE',
            p_id          => NULL,
            p_trabalho_id => p_trabalho_id,
            p_etapa_id    => v_etapa.etapa_id,
            p_nome        => v_etapa.nome);
    END LOOP;

    -- o motivo fica como nota interna do trabalho (só o laboratório a vê)
    PERFORM fn_comentario_crud(
        p_operacao      => 'CREATE',
        p_id            => NULL,
        p_trabalho_id   => p_trabalho_id,
        p_utilizador_id => p_utilizador_id,
        p_conteudo      => 'Trabalho reaberto: ' || trim(p_motivo));
END;
$BODY$;

COMMIT;
