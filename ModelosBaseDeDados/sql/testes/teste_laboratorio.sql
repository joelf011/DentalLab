-- Corre numa base instalada ou atualizada. Desfaz todas as alterações de teste.
BEGIN;

DO $$
DECLARE
    v_admin bigint;
    v_id smallint;
    v_original vw_laboratorio%ROWTYPE;
    v_atual vw_laboratorio%ROWTYPE;
BEGIN
    SELECT * INTO STRICT v_original FROM vw_laboratorio;
    IF v_original.id <> 1 OR v_original.nome IS DISTINCT FROM 'Laboratório Catarina Domingos' THEN
        RAISE EXCEPTION 'A linha inicial do laboratório não corresponde ao esperado';
    END IF;

    BEGIN
        INSERT INTO laboratorio (id, nome) VALUES (2, 'Segundo laboratório');
        RAISE EXCEPTION 'Foi permitido criar um segundo laboratório';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    BEGIN
        INSERT INTO laboratorio (nome) VALUES ('Segundo laboratório com ID por omissão');
        RAISE EXCEPTION 'Foi permitido duplicar a linha do laboratório';
    EXCEPTION WHEN unique_violation THEN
        NULL;
    END;

    SELECT id INTO STRICT v_admin FROM utilizador WHERE email = 'admin@dentallab.local';
    CALL pr_definir_utilizador(v_admin);
    v_id := fn_atualizar_laboratorio(p_email => 'geral@laboratorio.test', p_nif => '123456789');
    SELECT * INTO STRICT v_atual FROM vw_laboratorio;
    IF v_id IS DISTINCT FROM 1 OR v_atual.nif IS DISTINCT FROM '123456789'
       OR v_atual.email IS DISTINCT FROM 'geral@laboratorio.test'
       OR v_atual.nome IS DISTINCT FROM v_original.nome
       OR v_atual.morada IS DISTINCT FROM v_original.morada
       OR v_atual.telefone IS DISTINCT FROM v_original.telefone
       OR v_atual.apresentacao IS DISTINCT FROM v_original.apresentacao THEN
        RAISE EXCEPTION 'A alteração parcial modificou campos indevidos ou não gravou os enviados';
    END IF;

    BEGIN
        PERFORM fn_atualizar_laboratorio(p_nome => 'Não deve gravar', p_nif => '12345678');
        RAISE EXCEPTION 'Foi aceite um NIF inválido';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'O NIF do laboratório tem de ter 9 algarismos' THEN
            RAISE;
        END IF;
    END;

    BEGIN
        PERFORM fn_atualizar_laboratorio(p_nome => 'Não deve gravar', p_email => 'email@invalido');
        RAISE EXCEPTION 'Foi aceite um email inválido';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Indique um email válido para o laboratório' THEN
            RAISE;
        END IF;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM vw_laboratorio WHERE id = 1 AND nome = v_original.nome
            AND nif = v_atual.nif AND email = v_atual.email
    ) THEN
        RAISE EXCEPTION 'Os pedidos inválidos alteraram os dados';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM registo_auditoria
        WHERE utilizador_id = v_admin AND entidade_afetada = 'laboratorio'
          AND id_entidade_afetada = 1 AND acao = 'UPDATE'
          AND valores_anteriores ->> 'email' IS NOT DISTINCT FROM v_original.email
          AND valores_posteriores ->> 'email' = v_atual.email
          AND valores_posteriores ->> 'nif' = v_atual.nif
    ) THEN
        RAISE EXCEPTION 'Falta a auditoria com o autor e os valores antes e depois';
    END IF;

    RAISE NOTICE 'Linha única, alteração parcial, validações e auditoria verificadas.';
END;
$$;

ROLLBACK;

