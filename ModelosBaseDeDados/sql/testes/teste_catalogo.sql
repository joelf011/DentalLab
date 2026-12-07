-- Testa a natureza dos tipos e dos trabalhos numa base criada pelo script_completo.sql.
BEGIN;

DO $$
DECLARE
    v_admin bigint;
    v_cliente bigint;
    v_clinica bigint;
    v_tipo bigint;
    v_ordem bigint;
    v_trabalho bigint;
BEGIN
    SELECT id INTO STRICT v_admin FROM utilizador WHERE email = 'admin@dentallab.local';
    CALL pr_definir_utilizador(v_admin);

    -- Assinaturas usadas atualmente pela API, com e sem argumentos nomeados.
    v_tipo := fn_tipo_trabalho_crud('CREATE', NULL, p_nome => 'Tipo de teste da natureza');
    IF (SELECT natureza FROM vw_tipo_trabalho WHERE id = v_tipo) IS DISTINCT FROM 'FISICO' THEN
        RAISE EXCEPTION 'Esperava FISICO ao criar um tipo sem indicar natureza';
    END IF;

    PERFORM fn_tipo_trabalho_crud('UPDATE', v_tipo, p_natureza => 'digital');
    PERFORM fn_tipo_trabalho_crud('UPDATE', v_tipo, p_nome => 'Tipo digital de teste',
                                  p_descricao => 'Descrição revista', p_ativo => TRUE);
    IF (SELECT natureza FROM vw_tipo_trabalho WHERE id = v_tipo) IS DISTINCT FROM 'DIGITAL' THEN
        RAISE EXCEPTION 'Uma atualização sem natureza deve preservar DIGITAL';
    END IF;

    BEGIN
        PERFORM fn_tipo_trabalho_crud('UPDATE', v_tipo, p_natureza => 'INVALIDA');
        RAISE EXCEPTION 'Uma natureza inválida foi aceite';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    v_cliente := fn_registar_clinica('Clínica Teste Natureza', '509990121',
                                    'Rua do Teste, Viseu', NULL, 'natureza@teste.pt', 'HASH');
    SELECT id INTO STRICT v_clinica FROM utilizador WHERE cliente_id = v_cliente;
    PERFORM fn_aprovar_utilizador(v_clinica, v_admin);
    CALL pr_definir_utilizador(v_clinica);
    v_ordem := fn_ordem_trabalho_crud('CREATE', NULL,
        p_cliente_id => v_cliente, p_criado_por => v_clinica,
        p_nome_medico_responsavel => 'Dr. Teste', p_nome_paciente => 'Paciente Teste');

    v_trabalho := fn_trabalho_crud('CREATE', NULL, v_ordem, v_tipo, p_dentes => ARRAY[11]::smallint[]);
    IF (SELECT natureza FROM trabalho WHERE id = v_trabalho) IS DISTINCT FROM 'DIGITAL' THEN
        RAISE EXCEPTION 'O trabalho devia herdar DIGITAL do tipo';
    END IF;

    v_trabalho := fn_trabalho_crud('CREATE', NULL, v_ordem, v_tipo, 'FISICO', 'A2', ARRAY[21]::smallint[]);
    PERFORM fn_trabalho_crud('UPDATE', v_trabalho, p_cor => 'A3');
    IF (SELECT natureza FROM trabalho WHERE id = v_trabalho) IS DISTINCT FROM 'FISICO' THEN
        RAISE EXCEPTION 'O trabalho devia manter a natureza explícita FISICO';
    END IF;

    CALL pr_definir_utilizador(v_admin);
    PERFORM fn_tipo_trabalho_crud('DELETE', v_tipo);
    IF (SELECT ativo FROM vw_tipo_trabalho WHERE id = v_tipo) IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'A chamada existente de DELETE devia desativar o tipo';
    END IF;

    RAISE NOTICE 'Natureza por omissão, validação, herança e compatibilidade verificadas.';
END;
$$;

ROLLBACK;

