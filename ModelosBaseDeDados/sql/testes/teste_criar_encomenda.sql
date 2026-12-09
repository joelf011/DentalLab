-- Correr numa base de testes com os dados iniciais.
BEGIN;

DO $$
DECLARE
    v_admin bigint;
    v_cliente bigint;
    v_autor bigint;
    v_tipo bigint;
    v_etapas bigint[];
    v_ordem bigint;
    v_itens jsonb;
    v_antes bigint[];
    v_erro text;
    v_restricao text;
BEGIN
    SELECT id INTO STRICT v_admin FROM utilizador WHERE email = 'admin@dentallab.local';
    CALL pr_definir_utilizador(v_admin);
    v_tipo := fn_tipo_trabalho_crud('CREATE', NULL, 'Teste encomenda', p_natureza => 'DIGITAL');
    v_etapas := ARRAY[fn_etapa_crud('CREATE', NULL, 'Teste desenho'),
                      fn_etapa_crud('CREATE', NULL, 'Teste acabamento')];
    CALL pr_definir_etapas_tipo_trabalho(v_tipo, v_etapas);
    v_cliente := fn_registar_clinica('Clínica Teste Encomenda', '509990122',
                                     'Rua do Teste', NULL, 'encomenda@teste.pt', 'HASH');
    SELECT id INTO STRICT v_autor FROM utilizador WHERE cliente_id = v_cliente;
    PERFORM fn_aprovar_utilizador(v_autor, v_admin);
    CALL pr_definir_utilizador(v_autor);

    v_itens := jsonb_build_array(
        jsonb_build_object('tipo_trabalho_id', v_tipo, 'cor', 'A2', 'dentes', ARRAY[11,12]),
        jsonb_build_object('tipo_trabalho_id', v_tipo, 'natureza', 'FISICO', 'dentes', ARRAY[21]));
    v_ordem := fn_criar_encomenda(v_cliente, v_autor, 'Dra. Teste', 'Paciente', 'F',
                                  32::smallint, CURRENT_DATE + 7, 'Teste', v_itens);
    IF NOT EXISTS (SELECT 1 FROM ordem_trabalho WHERE id = v_ordem AND cliente_id = v_cliente
                   AND criado_por = v_autor AND nome_medico_responsavel = 'Dra. Teste'
                   AND nome_paciente = 'Paciente' AND sexo_paciente = 'F' AND idade_paciente = 32
                   AND data_proxima_consulta = CURRENT_DATE + 7 AND observacoes = 'Teste')
       OR (SELECT count(*) FROM trabalho WHERE ordem_trabalho_id = v_ordem) <> 2
       OR (SELECT array_agg(t.natureza || ':' || d.numero_fdi ORDER BY d.numero_fdi)
           FROM trabalho t JOIN trabalho_dente d ON d.trabalho_id = t.id
           WHERE t.ordem_trabalho_id = v_ordem)
           IS DISTINCT FROM ARRAY['DIGITAL:11','DIGITAL:12','FISICO:21']
       OR EXISTS (SELECT 1 FROM trabalho t WHERE t.ordem_trabalho_id = v_ordem
                  AND (t.tipo_trabalho_id <> v_tipo OR (t.natureza = 'DIGITAL' AND t.cor IS DISTINCT FROM 'A2')
                       OR (SELECT array_agg(etapa_id ORDER BY ordem) FROM etapa_trabalho
                           WHERE trabalho_id = t.id) IS DISTINCT FROM v_etapas)) THEN
        RAISE EXCEPTION 'Dados da encomenda, trabalhos, dentes ou etapas incorretos';
    END IF;

    -- O dente 19 passa o intervalo da API, mas viola a numeração FDI no segundo trabalho.
    v_antes := ARRAY[(SELECT count(*) FROM ordem_trabalho), (SELECT count(*) FROM trabalho),
                     (SELECT count(*) FROM trabalho_dente), (SELECT count(*) FROM etapa_trabalho),
                     (SELECT count(*) FROM registo_auditoria)];
    BEGIN
        PERFORM fn_criar_encomenda(v_cliente, v_autor, 'Dra. Teste',
            p_trabalhos => jsonb_set(v_itens, '{1,dentes}', '[19]'));
        RAISE EXCEPTION 'O segundo trabalho inválido foi aceite';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS v_restricao = CONSTRAINT_NAME;
        IF v_restricao <> 'ck_trabalho_dente_fdi' THEN RAISE; END IF;
    END;
    IF v_antes <> ARRAY[(SELECT count(*) FROM ordem_trabalho), (SELECT count(*) FROM trabalho),
                        (SELECT count(*) FROM trabalho_dente), (SELECT count(*) FROM etapa_trabalho),
                        (SELECT count(*) FROM registo_auditoria)] THEN
        RAISE EXCEPTION 'Ficaram registos após a falha do segundo trabalho';
    END IF;

    -- Comparar com a chamada direta feita atualmente pelo POST /ordens.
    PERFORM fn_tipo_trabalho_crud('DELETE', v_tipo);
    BEGIN
        PERFORM fn_trabalho_crud('CREATE', NULL, v_ordem, v_tipo, 'FISICO', NULL, ARRAY[21]::smallint[]);
    EXCEPTION WHEN raise_exception THEN
        v_erro := SQLERRM;
    END;
    BEGIN
        PERFORM fn_criar_encomenda(v_cliente, v_autor, 'Dra. Teste', p_trabalhos => v_itens);
        RAISE EXCEPTION 'Tipo inativo aceite';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM IS DISTINCT FROM v_erro THEN RAISE; END IF;
    END;
    BEGIN
        PERFORM fn_criar_encomenda(v_cliente, v_autor, 'Dra. Teste', p_trabalhos => '[]');
        RAISE EXCEPTION 'Encomenda vazia aceite';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Tem de indicar pelo menos um trabalho' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'Encomenda, rollback e erros verificados.';
END;
$$;

ROLLBACK;
