-- Teste das colunas que as vistas calculam para o site e a app (02_vistas.sql):
-- referência, estado da clínica, prazo e trabalhos da ordem (vw_ordem_trabalho), o trabalho do laboratório
-- (vw_trabalho_producao), a ordem de cada etapa, quem escreveu cada mensagem e o hash pelo id.
--
-- Como usar: abrir no Query Tool da BD abd_lab_cd e correr tudo (F5).
-- Os resultados aparecem no separador "Messages".
-- No fim, tudo é desfeito (ROLLBACK): a BD fica exatamente como estava.
-- Precisa dos dados de exemplo (07_dados_exemplo.sql): usa a primeira ordem e o primeiro trabalho.

-- Desfaz alguma transação que tenha ficado a meio neste separador (se não houver, só dá um aviso).
ROLLBACK;

BEGIN;

DO $$
DECLARE
    v_admin    bigint;
    v_clinica  bigint;
    v_ordem    bigint;
    v_trabalho bigint;
    v_hoje     date := (now() AT TIME ZONE 'Europe/Lisbon')::date;
    v_texto    text;
    v_dias     integer;
    n          integer;
    m          integer;
    v_estado   record;
    v_prazo    record;
BEGIN
    SELECT id INTO v_admin FROM vw_utilizador WHERE cargo = 'Administrador' AND ativo ORDER BY id LIMIT 1;
    SELECT id INTO v_ordem FROM vw_ordem_trabalho ORDER BY id LIMIT 1;
    SELECT id INTO v_trabalho FROM vw_trabalho WHERE ordem_trabalho_id = v_ordem ORDER BY id LIMIT 1;
    SELECT id INTO v_clinica FROM vw_utilizador
     WHERE cliente_id = (SELECT cliente_id FROM vw_ordem_trabalho WHERE id = v_ordem) ORDER BY id LIMIT 1;
    CALL pr_definir_utilizador(v_admin);

    -- 1. Referência: LCD-<ano>-<número com 4 algarismos>
    SELECT referencia INTO v_texto FROM vw_ordem_trabalho WHERE id = v_ordem;
    IF v_texto ~ '^LCD-[0-9]{4}-[0-9]{4,}$' THEN
        RAISE NOTICE '1. Referência da ordem %: %', v_ordem, v_texto;
    ELSE
        RAISE NOTICE '1. FALHOU: referência "%"', v_texto;
    END IF;

    -- 2. Estado da clínica, para cada um dos 8 estados
    FOR v_estado IN
        SELECT * FROM (VALUES ('Em avaliação', 'Iniciar'), ('Por iniciar', 'Iniciar'),
                              ('Em processamento', 'Processamento'), ('Em espera', 'Processamento'),
                              ('Em prova', 'Processamento'), ('Concluído', 'Concluído'),
                              ('Entregue', 'Concluído'), ('Rejeitado', 'Rejeitado')) AS e(estado, esperado)
    LOOP
        PERFORM fn_ordem_trabalho_crud('UPDATE', v_ordem,
            p_estado_ordem_id => (SELECT id FROM estado_ordem WHERE designacao = v_estado.estado),
            p_motivo_espera   => CASE WHEN v_estado.estado = 'Em espera' THEN 'Teste' END,
            p_motivo_rejeicao => CASE WHEN v_estado.estado = 'Rejeitado' THEN 'Teste' END);
        SELECT estado_cliente INTO v_texto FROM vw_ordem_trabalho WHERE id = v_ordem;
        IF v_texto = v_estado.esperado THEN
            RAISE NOTICE '2. % → a clínica vê "%"', v_estado.estado, v_texto;
        ELSE
            RAISE NOTICE '2. FALHOU: % → "%" (esperado: "%")', v_estado.estado, v_texto, v_estado.esperado;
        END IF;
    END LOOP;

    -- 3. Situação do prazo (com a ordem em processamento)
    PERFORM fn_ordem_trabalho_crud('UPDATE', v_ordem,
        p_estado_ordem_id => (SELECT id FROM estado_ordem WHERE designacao = 'Em processamento'));
    FOR v_prazo IN
        SELECT * FROM (VALUES (-1, 'Atrasado'), (0, 'Urgente'), (2, 'Urgente'), (5, 'Próximo'),
                              (7, 'Próximo'), (8, 'No prazo')) AS p(dias, esperado)
    LOOP
        PERFORM fn_ordem_trabalho_crud('UPDATE', v_ordem, p_prazo_entrega => v_hoje + v_prazo.dias);
        SELECT situacao_prazo, dias_para_prazo INTO v_texto, v_dias FROM vw_ordem_trabalho WHERE id = v_ordem;
        IF v_texto = v_prazo.esperado AND v_dias = v_prazo.dias THEN
            RAISE NOTICE '3. Prazo daqui a % dias: %', v_dias, v_texto;
        ELSE
            RAISE NOTICE '3. FALHOU: prazo daqui a % dias → % / % (esperado: %)', v_prazo.dias, v_dias, v_texto, v_prazo.esperado;
        END IF;
    END LOOP;
    -- uma ordem que já acabou não está atrasada
    PERFORM fn_ordem_trabalho_crud('UPDATE', v_ordem, p_prazo_entrega => v_hoje - 3,
        p_estado_ordem_id => (SELECT id FROM estado_ordem WHERE designacao = 'Entregue'));
    SELECT situacao_prazo INTO v_texto FROM vw_ordem_trabalho WHERE id = v_ordem;
    RAISE NOTICE '3. Entregue, com o prazo passado: % (esperado: NULL)', COALESCE(v_texto, 'NULL');
    PERFORM fn_ordem_trabalho_crud('UPDATE', v_ordem,
        p_estado_ordem_id => (SELECT id FROM estado_ordem WHERE designacao = 'Em processamento'));

    -- 4. Os trabalhos da ordem, em JSON, sem a etapa de produção
    SELECT jsonb_array_length(trabalhos), count(*) FILTER (WHERE x ? 'etapa_atual')
      INTO n, m
      FROM vw_ordem_trabalho, jsonb_array_elements(trabalhos) x
     WHERE id = v_ordem
     GROUP BY trabalhos;
    SELECT count(*) INTO v_dias FROM vw_trabalho WHERE ordem_trabalho_id = v_ordem;
    IF n = v_dias AND m = 0 THEN
        RAISE NOTICE '4. A ordem traz os seus % trabalhos, sem a etapa de produção', n;
    ELSE
        RAISE NOTICE '4. FALHOU: % trabalhos no JSON (esperado: %), % com etapa_atual', n, v_dias, m;
    END IF;

    -- 5. O trabalho do laboratório: todas as etapas, pela ordem, e a ordem aberta
    SELECT jsonb_array_length(etapas) INTO n FROM vw_trabalho_producao WHERE id = v_trabalho;
    SELECT count(*) INTO m FROM vw_etapa_trabalho WHERE trabalho_id = v_trabalho;
    SELECT ordem_aberta::text INTO v_texto FROM vw_trabalho_producao WHERE id = v_trabalho;
    IF n = m AND v_texto = 'true' THEN
        RAISE NOTICE '5. Trabalho %: % etapas, ordem aberta', v_trabalho, n;
    ELSE
        RAISE NOTICE '5. FALHOU: % etapas (esperado: %), ordem aberta = %', n, m, v_texto;
    END IF;

    -- 6. A etapa atual e o seu responsável
    PERFORM fn_etapa_trabalho_crud('UPDATE',
        (SELECT etapa_trabalho_id FROM vw_trabalho_etapa_atual WHERE trabalho_id = v_trabalho),
        p_responsavel_id => v_admin);
    SELECT responsavel_atual INTO v_texto FROM vw_trabalho_producao WHERE id = v_trabalho;
    RAISE NOTICE '6. Responsável da etapa atual: % (esperado: o administrador)', v_texto;

    -- 7. Cada etapa sabe a sua ordem
    SELECT count(*) INTO n FROM vw_etapa_trabalho WHERE trabalho_id = v_trabalho AND ordem_trabalho_id = v_ordem;
    RAISE NOTICE '7. Etapas do trabalho % com a ordem %: % (esperado: %)', v_trabalho, v_ordem, n, m;

    -- 8. Quem escreveu cada mensagem
    PERFORM fn_comentario_crud('CREATE', NULL, p_ordem_trabalho_id => v_ordem,
                               p_utilizador_id => v_clinica, p_conteudo => 'Da clínica.');
    PERFORM fn_comentario_crud('CREATE', NULL, p_ordem_trabalho_id => v_ordem,
                               p_utilizador_id => v_admin, p_conteudo => 'Do laboratório.');
    SELECT count(*) FILTER (WHERE da_clinica), count(*) FILTER (WHERE NOT da_clinica) INTO n, m
      FROM vw_comentario WHERE ordem_trabalho_id = v_ordem AND conteudo IN ('Da clínica.', 'Do laboratório.');
    RAISE NOTICE '8. Mensagens da clínica: %, do laboratório: % (esperado: 1 e 1)', n, m;

    -- 9. O hash pelo id: existe numa conta ativa, NULL numa desativada
    SELECT count(*) INTO n FROM (SELECT fn_utilizador_password_hash(v_admin) AS h) x WHERE h IS NOT NULL;
    PERFORM fn_utilizador_crud('DELETE', v_clinica);
    SELECT count(*) INTO m FROM (SELECT fn_utilizador_password_hash(v_clinica) AS h) x WHERE h IS NULL;
    RAISE NOTICE '9. Hash da conta ativa: % / conta desativada sem hash: % (esperado: 1 e 1)', n, m;

    RAISE NOTICE 'Teste terminado sem problemas.';
END
$$;

-- Desfaz tudo o que o teste criou.
ROLLBACK;
