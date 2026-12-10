-- Teste das ordens de trabalho: aceitar, rejeitar, mudanças de estado (pr_mudar_estado_ordem),
-- reabrir um trabalho concluído (pr_reabrir_trabalho) e o resumo do painel (vw_resumo_ordens).
--
-- Como usar: abrir no Query Tool da BD abd_lab_cd e correr tudo (F5).
-- Os resultados aparecem no separador "Messages".
-- No fim, tudo é desfeito (ROLLBACK): a BD fica exatamente como estava.
-- Não precisa dos dados de exemplo: cria os seus próprios dados (e o resumo é comparado
-- com o que já havia antes, para funcionar também numa BD com dados).

-- Desfaz alguma transação que tenha ficado a meio neste separador (se não houver, só dá um aviso).
ROLLBACK;

BEGIN;

DO $$
DECLARE
    v_admin     bigint;
    v_colab     bigint;
    v_cliente   bigint;
    v_clinica   bigint;
    v_tipo      bigint;
    v_etapas    bigint[];
    v_ordem_a   bigint;   -- aceite e feita até ao fim; depois reaberta
    v_ordem_b   bigint;   -- rejeitada
    v_ordem_c   bigint;   -- fica "Em avaliação"
    v_ordem_d   bigint;   -- fica "Em espera"
    v_ordem_e   bigint;   -- fica atrasada
    v_trab_a    bigint;
    v_trab_e    bigint;
    v_etapa     record;
    v_ordem     record;
    v_antes     record;
    v_depois    record;
    v_repetir   bigint;
    v_lista     bigint[];
    v_codigo    text;
    n           integer;
BEGIN
    -- 0. Preparação: administrador, colaborador, clínica aprovada e um tipo de trabalho com 3 etapas
    SELECT * INTO v_antes FROM vw_resumo_ordens;

    SELECT id INTO v_admin FROM utilizador WHERE email = 'admin@dentallab.local';
    CALL pr_definir_utilizador(v_admin);

    v_colab := fn_utilizador_crud(
        p_operacao => 'CREATE', p_id => NULL,
        p_cargo_id => (SELECT id FROM cargo WHERE designacao = 'Colaborador'),
        p_nome => 'Colaborador Ordens', p_email => 'colab.ordens@teste.pt', p_password_hash => 'HASH',
        p_aprovado_por => v_admin);

    v_cliente := fn_registar_clinica('Clínica Ordens', '509990188', 'Rua B, Viseu', NULL, 'ordens@clinica.pt', 'HASH');
    SELECT id INTO v_clinica FROM utilizador WHERE cliente_id = v_cliente;
    PERFORM fn_aprovar_utilizador(v_clinica, v_admin);

    INSERT INTO etapa(nome) VALUES ('Ordens 1 Modelo'), ('Ordens 2 Prova'), ('Ordens 3 Acabamento');
    v_tipo := fn_tipo_trabalho_crud('CREATE', NULL, 'Tipo Teste Ordens');
    v_etapas := ARRAY(SELECT id FROM etapa WHERE nome LIKE 'Ordens %' ORDER BY nome);
    CALL pr_definir_etapas_tipo_trabalho(v_tipo, v_etapas);

    -- 5 ordens da mesma clínica, todas "Em avaliação"
    CALL pr_definir_utilizador(v_clinica);
    v_ordem_a := fn_ordem_trabalho_crud(p_operacao => 'CREATE', p_id => NULL, p_cliente_id => v_cliente,
        p_criado_por => v_clinica, p_nome_medico_responsavel => 'Dr. A', p_natureza => 'FISICO');
    v_ordem_b := fn_ordem_trabalho_crud(p_operacao => 'CREATE', p_id => NULL, p_cliente_id => v_cliente,
        p_criado_por => v_clinica, p_nome_medico_responsavel => 'Dr. B', p_natureza => 'FISICO');
    v_ordem_c := fn_ordem_trabalho_crud(p_operacao => 'CREATE', p_id => NULL, p_cliente_id => v_cliente,
        p_criado_por => v_clinica, p_nome_medico_responsavel => 'Dr. C', p_natureza => 'FISICO');
    v_ordem_d := fn_ordem_trabalho_crud(p_operacao => 'CREATE', p_id => NULL, p_cliente_id => v_cliente,
        p_criado_por => v_clinica, p_nome_medico_responsavel => 'Dr. D', p_natureza => 'FISICO');
    v_ordem_e := fn_ordem_trabalho_crud(p_operacao => 'CREATE', p_id => NULL, p_cliente_id => v_cliente,
        p_criado_por => v_clinica, p_nome_medico_responsavel => 'Dr. E', p_natureza => 'DIGITAL');
    v_trab_a := fn_trabalho_crud('CREATE', NULL, v_ordem_a, v_tipo, 'A2', ARRAY[11, 12]::smallint[]);
    v_trab_e := fn_trabalho_crud('CREATE', NULL, v_ordem_e, v_tipo, NULL, ARRAY[21]::smallint[]);
    RAISE NOTICE '0. Preparação feita: ordens % (A), % (B), % (C), % (D), % (E)',
        v_ordem_a, v_ordem_b, v_ordem_c, v_ordem_d, v_ordem_e;

    -- -----------------------------------------------------------------
    -- Aceitar e rejeitar
    -- -----------------------------------------------------------------

    -- 1. Aceitar a ordem A: fica "Por iniciar", com prazo e quem a aceitou
    CALL pr_aceitar_ordem(v_ordem_a, v_admin, current_date + 2);
    SELECT * INTO v_ordem FROM vw_ordem_trabalho WHERE id = v_ordem_a;
    RAISE NOTICE '1. Ordem A aceite: estado "%" (esperado: Por iniciar), prazo %, aceite: % (esperado: true)',
        v_ordem.estado, v_ordem.prazo_entrega, v_ordem.data_aceitacao IS NOT NULL;

    -- 2. Aceitar outra vez a mesma ordem: erro 409
    BEGIN
        CALL pr_aceitar_ordem(v_ordem_a, v_admin, current_date + 5);
        RAISE NOTICE '2. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_codigo = RETURNED_SQLSTATE;
        RAISE NOTICE '2. Erro esperado (código %, esperado: 55000): %', v_codigo, SQLERRM;
    END;

    -- 3. Rejeitar sem motivo: erro
    BEGIN
        CALL pr_mudar_estado_ordem(v_ordem_b, v_admin, 'Rejeitado');
        RAISE NOTICE '3. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '3. Erro esperado: %', SQLERRM;
    END;

    -- 4. Rejeitar com motivo: fica "Rejeitado" e o motivo fica guardado
    CALL pr_mudar_estado_ordem(v_ordem_b, v_admin, 'Rejeitado', 'Falta a impressão digital');
    SELECT * INTO v_ordem FROM vw_ordem_trabalho WHERE id = v_ordem_b;
    RAISE NOTICE '4. Ordem B: estado "%" (esperado: Rejeitado), motivo "%"', v_ordem.estado, v_ordem.motivo_rejeicao;

    -- -----------------------------------------------------------------
    -- Mudanças de estado inválidas (todas dão erro 409)
    -- -----------------------------------------------------------------

    -- 5. Rejeitado -> Em avaliação
    BEGIN
        CALL pr_mudar_estado_ordem(v_ordem_b, v_admin, 'Em avaliação');
        RAISE NOTICE '5. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_codigo = RETURNED_SQLSTATE;
        RAISE NOTICE '5. Erro esperado (código %, esperado: 55000): %', v_codigo, SQLERRM;
    END;

    -- 6. Em avaliação -> Por iniciar (só com pr_aceitar_ordem)
    BEGIN
        CALL pr_mudar_estado_ordem(v_ordem_c, v_admin, 'Por iniciar');
        RAISE NOTICE '6. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_codigo = RETURNED_SQLSTATE;
        RAISE NOTICE '6. Erro esperado (código %, esperado: 55000): %', v_codigo, SQLERRM;
    END;

    -- 7. Por iniciar -> Concluído (salta a produção)
    BEGIN
        CALL pr_mudar_estado_ordem(v_ordem_a, v_admin, 'Concluído');
        RAISE NOTICE '7. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_codigo = RETURNED_SQLSTATE;
        RAISE NOTICE '7. Erro esperado (código %, esperado: 55000): %', v_codigo, SQLERRM;
    END;

    -- 8. Por iniciar -> Entregue
    BEGIN
        CALL pr_mudar_estado_ordem(v_ordem_a, v_admin, 'Entregue');
        RAISE NOTICE '8. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_codigo = RETURNED_SQLSTATE;
        RAISE NOTICE '8. Erro esperado (código %, esperado: 55000): %', v_codigo, SQLERRM;
    END;

    -- 9. Estado que não existe: erro 400 (sem código especial)
    BEGIN
        CALL pr_mudar_estado_ordem(v_ordem_a, v_admin, 'Perdido');
        RAISE NOTICE '9. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '9. Erro esperado: %', SQLERRM;
    END;

    -- 10. Ordem que não existe: erro 404
    BEGIN
        CALL pr_mudar_estado_ordem(-1, v_admin, 'Em espera', 'x');
        RAISE NOTICE '10. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_codigo = RETURNED_SQLSTATE;
        RAISE NOTICE '10. Erro esperado (código %, esperado: P0002): %', v_codigo, SQLERRM;
    END;

    -- -----------------------------------------------------------------
    -- Mudanças de estado válidas
    -- -----------------------------------------------------------------

    -- 11. D: aceitar e pôr "Em espera" (sem motivo dá erro, com motivo fica)
    CALL pr_aceitar_ordem(v_ordem_d, v_admin, current_date + 10);
    BEGIN
        CALL pr_mudar_estado_ordem(v_ordem_d, v_admin, 'Em espera', '   ');
        RAISE NOTICE '11. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '11. Erro esperado: %', SQLERRM;
    END;
    CALL pr_mudar_estado_ordem(v_ordem_d, v_admin, 'Em espera', 'À espera do molde');
    SELECT * INTO v_ordem FROM vw_ordem_trabalho WHERE id = v_ordem_d;
    RAISE NOTICE '    Ordem D: estado "%" (esperado: Em espera), motivo "%"', v_ordem.estado, v_ordem.motivo_espera;

    -- 12. E: aceitar, pôr "Em processamento" -> "Em prova" -> "Em processamento"
    CALL pr_aceitar_ordem(v_ordem_e, v_admin, current_date + 10);
    CALL pr_mudar_estado_ordem(v_ordem_e, v_admin, 'Em processamento');
    CALL pr_mudar_estado_ordem(v_ordem_e, v_admin, 'Em prova');
    CALL pr_mudar_estado_ordem(v_ordem_e, v_admin, 'Em processamento');
    SELECT * INTO v_ordem FROM vw_ordem_trabalho WHERE id = v_ordem_e;
    RAISE NOTICE '12. Ordem E: estado "%" (esperado: Em processamento), data de início preenchida: % (esperado: true)',
        v_ordem.estado, v_ordem.data_inicio IS NOT NULL;

    -- 13. A clínica foi avisada de cada mudança de estado da ordem E (aceitar + 3 mudanças)
    SELECT count(*) INTO n FROM notificacao WHERE ordem_trabalho_id = v_ordem_e AND utilizador_id = v_clinica;
    RAISE NOTICE '13. Notificações da clínica sobre a ordem E: % (esperado: 4)', n;

    -- -----------------------------------------------------------------
    -- Resumo do painel (vw_resumo_ordens)
    -- -----------------------------------------------------------------

    -- E passa a estar atrasada (prazo ontem); A tem o prazo daqui a 2 dias
    PERFORM fn_ordem_trabalho_crud(p_operacao => 'UPDATE', p_id => v_ordem_e,
        p_prazo_entrega => current_date - 1);

    -- 14. Diferenças em relação ao que já havia antes do teste:
    --     por receber +1 (C), em produção +2 (A e E), em espera +1 (D),
    --     perto do prazo +1 (A), atrasadas +1 (E), concluídas este mês +0
    SELECT * INTO v_depois FROM vw_resumo_ordens;
    RAISE NOTICE '14. Resumo: por receber +% (esperado: 1), em produção +% (esperado: 2), em espera +% (esperado: 1)',
        v_depois.por_receber - v_antes.por_receber,
        v_depois.em_producao - v_antes.em_producao,
        v_depois.em_espera   - v_antes.em_espera;
    RAISE NOTICE '    perto do prazo +% (esperado: 1), atrasadas +% (esperado: 1), concluídas este mês +% (esperado: 0)',
        v_depois.perto_prazo    - v_antes.perto_prazo,
        v_depois.atrasadas      - v_antes.atrasadas,
        v_depois.concluidas_mes - v_antes.concluidas_mes;

    -- 15. Fazer as 3 etapas da ordem A: passa a "Concluído" sozinha e conta como concluída este mês
    FOR v_etapa IN SELECT * FROM etapa_trabalho WHERE trabalho_id = v_trab_a ORDER BY ordem LOOP
        CALL pr_iniciar_etapa(v_etapa.id, v_colab);
        CALL pr_concluir_etapa(v_etapa.id, v_colab);
    END LOOP;
    SELECT * INTO v_ordem FROM vw_ordem_trabalho WHERE id = v_ordem_a;
    SELECT * INTO v_depois FROM vw_resumo_ordens;
    RAISE NOTICE '15. Ordem A: estado "%" (esperado: Concluído). Resumo: concluídas este mês +% (esperado: 1), em produção +% (esperado: 1)',
        v_ordem.estado,
        v_depois.concluidas_mes - v_antes.concluidas_mes,
        v_depois.em_producao    - v_antes.em_producao;

    -- -----------------------------------------------------------------
    -- Reabrir um trabalho concluído (pr_reabrir_trabalho)
    -- -----------------------------------------------------------------

    SELECT id INTO v_repetir FROM etapa_trabalho WHERE trabalho_id = v_trab_a AND ordem = 2;

    -- 16. Reabrir um trabalho de uma ordem que não está concluída (E): erro 409
    --     (o CALL não aceita subconsultas nos argumentos: a lista vai primeiro para uma variável)
    v_lista := ARRAY(SELECT id FROM etapa_trabalho WHERE trabalho_id = v_trab_e AND ordem = 1);
    BEGIN
        CALL pr_reabrir_trabalho(v_trab_e, v_admin, 'Cor errada', current_date + 5, v_lista);
        RAISE NOTICE '16. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_codigo = RETURNED_SQLSTATE;
        RAISE NOTICE '16. Erro esperado (código %, esperado: 55000): %', v_codigo, SQLERRM;
    END;

    -- 17. Reabrir sem motivo: erro
    BEGIN
        CALL pr_reabrir_trabalho(v_trab_a, v_admin, '  ', current_date + 5, ARRAY[v_repetir]);
        RAISE NOTICE '17. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '17. Erro esperado: %', SQLERRM;
    END;

    -- 18. Reabrir com o prazo no passado: erro
    BEGIN
        CALL pr_reabrir_trabalho(v_trab_a, v_admin, 'Cor errada', current_date - 1, ARRAY[v_repetir]);
        RAISE NOTICE '18. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '18. Erro esperado: %', SQLERRM;
    END;

    -- 19. Reabrir sem etapas a repetir: erro
    BEGIN
        CALL pr_reabrir_trabalho(v_trab_a, v_admin, 'Cor errada', current_date + 5, ARRAY[]::bigint[]);
        RAISE NOTICE '19. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '19. Erro esperado: %', SQLERRM;
    END;

    -- 20. Reabrir com uma etapa de outro trabalho: erro (e nada fica gravado)
    BEGIN
        CALL pr_reabrir_trabalho(v_trab_a, v_admin, 'Cor errada', current_date + 5, v_lista);
        RAISE NOTICE '20. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '20. Erro esperado: %', SQLERRM;
    END;
    SELECT * INTO v_ordem FROM vw_ordem_trabalho WHERE id = v_ordem_a;
    RAISE NOTICE '    Ordem A continua "%" (esperado: Concluído)', v_ordem.estado;

    -- 21. A clínica não pode reabrir: erro
    BEGIN
        CALL pr_reabrir_trabalho(v_trab_a, v_clinica, 'Cor errada', current_date + 5, ARRAY[v_repetir]);
        RAISE NOTICE '21. FALHOU: devia ter dado erro';
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE '21. Erro esperado: %', SQLERRM;
    END;

    -- 22. Reabrir a repetir a 2.ª etapa: a ordem volta a "Em processamento" com o prazo novo,
    --     sem data de conclusão, com uma 4.ª etapa por iniciar e a nota interna do motivo
    CALL pr_reabrir_trabalho(v_trab_a, v_admin, 'A cor não corresponde', current_date + 6, ARRAY[v_repetir]);
    SELECT * INTO v_ordem FROM vw_ordem_trabalho WHERE id = v_ordem_a;
    RAISE NOTICE '22. Ordem A: estado "%" (esperado: Em processamento), prazo % (esperado: %), data de conclusão vazia: % (esperado: true)',
        v_ordem.estado, v_ordem.prazo_entrega, current_date + 6, v_ordem.data_conclusao IS NULL;
    SELECT * INTO v_etapa FROM etapa_trabalho WHERE trabalho_id = v_trab_a ORDER BY ordem DESC LIMIT 1;
    RAISE NOTICE '    Etapa nova: ordem % (esperado: 4), nome "%" (esperado: Ordens 2 Prova), por iniciar: % (esperado: true)',
        v_etapa.ordem, v_etapa.nome, v_etapa.data_inicio IS NULL AND v_etapa.responsavel_id IS NULL;
    SELECT count(*) INTO n FROM comentario
    WHERE trabalho_id = v_trab_a AND conteudo = 'Trabalho reaberto: A cor não corresponde';
    RAISE NOTICE '    Nota interna com o motivo: % (esperado: 1)', n;

    -- 23. Fazer a etapa repetida: a ordem volta a "Concluído" sozinha (trigger das etapas)
    CALL pr_iniciar_etapa(v_etapa.id, v_colab);
    CALL pr_concluir_etapa(v_etapa.id, v_colab);
    SELECT * INTO v_ordem FROM vw_ordem_trabalho WHERE id = v_ordem_a;
    RAISE NOTICE '23. Ordem A: estado "%" (esperado: Concluído), data de conclusão preenchida: % (esperado: true)',
        v_ordem.estado, v_ordem.data_conclusao IS NOT NULL;

    -- 24. Entregar e reabrir outra vez (também se reabre uma ordem entregue), a repetir 2 etapas
    CALL pr_mudar_estado_ordem(v_ordem_a, v_admin, 'Entregue');
    v_lista := ARRAY(SELECT id FROM etapa_trabalho WHERE trabalho_id = v_trab_a AND ordem IN (1, 3) ORDER BY ordem);
    CALL pr_reabrir_trabalho(v_trab_a, v_admin, 'Partiu na prova', current_date, v_lista);
    SELECT * INTO v_ordem FROM vw_ordem_trabalho WHERE id = v_ordem_a;
    SELECT count(*) INTO n FROM etapa_trabalho WHERE trabalho_id = v_trab_a AND data_inicio IS NULL;
    RAISE NOTICE '24. Ordem A: estado "%" (esperado: Em processamento), data de entrega vazia: % (esperado: true), etapas por iniciar: % (esperado: 2)',
        v_ordem.estado, v_ordem.data_entrega IS NULL, n;

    RAISE NOTICE 'Teste terminado sem problemas.';
END
$$;

-- Desfaz tudo o que o teste criou.
ROLLBACK;
