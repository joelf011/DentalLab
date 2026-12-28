-- Teste da prova clínica (trigger trg_etapa_trabalho_atualizar_ordem, 05_triggers.sql):
-- a prova não pára a produção. Com a ordem "Em prova", iniciar ou concluir uma etapa
-- põe a ordem outra vez "Em processamento"; concluir a última etapa põe-na "Concluído".
-- Também confirma o progresso que a clínica vê (vw_ordem_trabalho: etapas_concluidas e etapas_total).
--
-- Como usar: abrir no Query Tool da BD abd_lab_cd e correr tudo (F5).
-- Os resultados aparecem no separador "Messages".
-- No fim, tudo é desfeito (ROLLBACK): a BD fica exatamente como estava.
-- Não precisa dos dados de exemplo: cria os seus próprios dados.

-- Desfaz alguma transação que tenha ficado a meio neste separador (se não houver, só dá um aviso).
ROLLBACK;

BEGIN;

DO $$
DECLARE
    v_admin   bigint;
    v_colab   bigint;
    v_cliente bigint;
    v_clinica bigint;
    v_tipo    bigint;
    v_ordem   bigint;
    v_trab    bigint;
    v_etapas  bigint[];
    v_estado  text;
    v_resp    bigint;
    v_inicio  timestamptz;
    v_feitas  integer;
    v_total   integer;
    n         integer;
BEGIN
    -- 0. Preparação: administrador, colaborador, clínica aprovada e um tipo com 4 etapas
    SELECT id INTO v_admin FROM utilizador WHERE email = 'admin@dentallab.local';
    CALL pr_definir_utilizador(v_admin);

    v_colab := fn_utilizador_crud(
        p_operacao => 'CREATE', p_id => NULL,
        p_cargo_id => (SELECT id FROM cargo WHERE designacao = 'Colaborador'),
        p_nome => 'Colaborador Prova', p_email => 'colab.prova@teste.pt', p_password_hash => 'HASH',
        p_aprovado_por => v_admin);

    v_cliente := fn_registar_clinica('Clínica Prova', '509990196', 'Rua P, Viseu', NULL, 'prova@clinica.pt', 'HASH');
    SELECT id INTO v_clinica FROM utilizador WHERE cliente_id = v_cliente;
    PERFORM fn_aprovar_utilizador(v_clinica, v_admin);

    INSERT INTO etapa(nome) VALUES ('Prova 1 Modelo'), ('Prova 2 Estrutura'), ('Prova 3 Acabamento'), ('Prova 4 Controlo');
    v_tipo := fn_tipo_trabalho_crud('CREATE', NULL, 'Tipo Teste Prova');
    v_etapas := ARRAY(SELECT id FROM etapa WHERE nome LIKE 'Prova %' ORDER BY nome);
    CALL pr_definir_etapas_tipo_trabalho(v_tipo, v_etapas);

    CALL pr_definir_utilizador(v_clinica);
    v_ordem := fn_ordem_trabalho_crud(p_operacao => 'CREATE', p_id => NULL, p_cliente_id => v_cliente,
        p_criado_por => v_clinica, p_nome_medico_responsavel => 'Dr. Prova', p_natureza => 'FISICO');
    v_trab := fn_trabalho_crud('CREATE', NULL, v_ordem, v_tipo, 'A2', ARRAY[11]::smallint[]);
    v_etapas := ARRAY(SELECT id FROM etapa_trabalho WHERE trabalho_id = v_trab ORDER BY ordem);

    CALL pr_definir_utilizador(v_admin);
    CALL pr_aceitar_ordem(v_ordem, v_admin, current_date + 10);
    RAISE NOTICE '0. Preparação feita: ordem % com 4 etapas, aceite', v_ordem;

    -- 1. Começar a primeira etapa: "Por iniciar" passa a "Em processamento" (já era assim)
    CALL pr_definir_utilizador(v_colab);
    CALL pr_iniciar_etapa(v_etapas[1], v_colab);
    SELECT estado INTO v_estado FROM vw_ordem_trabalho WHERE id = v_ordem;
    IF v_estado <> 'Em processamento' THEN
        RAISE EXCEPTION '1. Esperado "Em processamento", ficou "%"', v_estado;
    END IF;
    RAISE NOTICE '1. Etapa 1 iniciada: a ordem está "%"', v_estado;

    -- 2. Concluir com destino "prova": a ordem vai para a prova clínica
    CALL pr_concluir_etapa(v_etapas[1], v_colab, 'livre', NULL, 'prova');
    SELECT estado INTO v_estado FROM vw_ordem_trabalho WHERE id = v_ordem;
    IF v_estado <> 'Em prova' THEN
        RAISE EXCEPTION '2. Esperado "Em prova", ficou "%"', v_estado;
    END IF;
    RAISE NOTICE '2. Etapa 1 concluída para a prova: a ordem está "%"', v_estado;

    -- o progresso da clínica: 1 de 4 etapas
    SELECT etapas_concluidas, etapas_total INTO v_feitas, v_total FROM vw_ordem_trabalho WHERE id = v_ordem;
    IF v_feitas <> 1 OR v_total <> 4 THEN
        RAISE EXCEPTION '2. Esperado o progresso 1 de 4, ficou % de %', v_feitas, v_total;
    END IF;
    RAISE NOTICE '2. Progresso da clínica: % de % etapas', v_feitas, v_total;

    -- 3. Na prova, começar a etapa seguinte: a ordem volta a "Em processamento"
    --    e a clínica recebe o aviso da mudança de estado
    CALL pr_iniciar_etapa(v_etapas[2], v_colab);
    SELECT estado INTO v_estado FROM vw_ordem_trabalho WHERE id = v_ordem;
    IF v_estado <> 'Em processamento' THEN
        RAISE EXCEPTION '3. Esperado "Em processamento", ficou "%"', v_estado;
    END IF;
    SELECT count(*) INTO n FROM notificacao
    WHERE utilizador_id = v_clinica AND ordem_trabalho_id = v_ordem AND mensagem LIKE '%"Em processamento"%';
    IF n = 0 THEN
        RAISE EXCEPTION '3. A clínica não recebeu o aviso de "Em processamento"';
    END IF;
    RAISE NOTICE '3. Etapa 2 iniciada na prova: a ordem está "%" e a clínica foi avisada', v_estado;

    -- 4. Concluir outra vez para a prova, com "atribuir a mim": a ordem fica "Em prova"
    --    e a etapa seguinte fica só atribuída (inicia-se quando a prova acabar)
    CALL pr_concluir_etapa(v_etapas[2], v_colab, 'eu', NULL, 'prova');
    SELECT estado INTO v_estado FROM vw_ordem_trabalho WHERE id = v_ordem;
    SELECT responsavel_id, data_inicio INTO v_resp, v_inicio FROM etapa_trabalho WHERE id = v_etapas[3];
    IF v_estado <> 'Em prova' OR v_resp IS DISTINCT FROM v_colab OR v_inicio IS NOT NULL THEN
        RAISE EXCEPTION '4. Esperado "Em prova" e a etapa 3 só atribuída; ficou "%", responsável %, início %',
            v_estado, v_resp, v_inicio;
    END IF;
    RAISE NOTICE '4. Etapa 2 concluída para a prova: a ordem está "%" e a etapa 3 ficou atribuída', v_estado;

    -- 5. Uma etapa que já estava a decorrer quando a ordem foi para a prova:
    --    ao concluí-la, a ordem volta a "Em processamento"
    CALL pr_iniciar_etapa(v_etapas[3], v_colab);
    CALL pr_definir_utilizador(v_admin);
    CALL pr_mudar_estado_ordem(v_ordem, v_admin, 'Em prova');
    CALL pr_definir_utilizador(v_colab);
    CALL pr_concluir_etapa(v_etapas[3], v_colab);
    SELECT estado INTO v_estado FROM vw_ordem_trabalho WHERE id = v_ordem;
    IF v_estado <> 'Em processamento' THEN
        RAISE EXCEPTION '5. Esperado "Em processamento", ficou "%"', v_estado;
    END IF;
    RAISE NOTICE '5. Etapa 3 concluída na prova: a ordem está "%"', v_estado;

    -- 6. A última etapa concluída na prova: a ordem fica "Concluído"
    CALL pr_iniciar_etapa(v_etapas[4], v_colab);
    CALL pr_definir_utilizador(v_admin);
    CALL pr_mudar_estado_ordem(v_ordem, v_admin, 'Em prova');
    CALL pr_definir_utilizador(v_colab);
    CALL pr_concluir_etapa(v_etapas[4], v_colab);
    SELECT estado INTO v_estado FROM vw_ordem_trabalho WHERE id = v_ordem;
    IF v_estado <> 'Concluído' THEN
        RAISE EXCEPTION '6. Esperado "Concluído", ficou "%"', v_estado;
    END IF;
    RAISE NOTICE '6. Última etapa concluída na prova: a ordem está "%"', v_estado;
    SELECT etapas_concluidas, etapas_total INTO v_feitas, v_total FROM vw_ordem_trabalho WHERE id = v_ordem;
    IF v_feitas <> 4 OR v_total <> 4 THEN
        RAISE EXCEPTION '6. Esperado o progresso 4 de 4, ficou % de %', v_feitas, v_total;
    END IF;
    RAISE NOTICE '6. Progresso da clínica: % de % etapas', v_feitas, v_total;

    RAISE NOTICE 'Teste terminado sem problemas.';
END
$$;

-- Desfaz tudo o que o teste criou.
ROLLBACK;
