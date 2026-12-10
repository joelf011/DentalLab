-- Teste do colaborador ausente (coluna utilizador.ausente e fn_utilizador_crud, 03_funcoes.sql)
-- e da regra "quem está ausente não recebe etapas novas" (fn_etapa_trabalho_crud, 03_funcoes.sql).
--
-- Como usar: abrir no Query Tool da BD abd_lab_cd e correr tudo (F5).
-- Os resultados aparecem no separador "Messages".
-- No fim, tudo é desfeito (ROLLBACK): a BD fica exatamente como estava.

-- Desfaz alguma transação que tenha ficado a meio neste separador (se não houver, só dá um aviso).
ROLLBACK;

BEGIN;

DO $$
DECLARE
    v_admin    bigint;
    v_conta    bigint;
    v_clinica  bigint;
    v_ausente  boolean;
    v_texto    text;
    v_etapa    bigint;
    v_resp     bigint;
    v_fim      timestamptz;
BEGIN
    SELECT id INTO v_admin FROM vw_utilizador WHERE cargo = 'Administrador' AND ativo ORDER BY id LIMIT 1;
    -- quem faz as alterações (é o que a API faz antes de cada escrita)
    CALL pr_definir_utilizador(v_admin);

    -- Uma conta de teste do laboratório
    v_conta := fn_utilizador_crud('CREATE', NULL,
        p_cargo_id     => (SELECT id FROM cargo WHERE designacao = 'Colaborador'),
        p_nome         => 'Colaborador Teste Ausente',
        p_email        => 'ausente@teste.pt',
        p_password_hash => 'HASH',
        p_aprovado_por => v_admin);

    -- 1. Uma conta nova não está ausente
    SELECT ausente INTO v_ausente FROM vw_utilizador WHERE id = v_conta;
    RAISE NOTICE '1. Conta nova: ausente = % (esperado: false)', v_ausente;

    -- 2. Marcar como ausente
    PERFORM fn_utilizador_crud('UPDATE', v_conta, p_ausente => TRUE);
    SELECT ausente INTO v_ausente FROM vw_utilizador WHERE id = v_conta;
    IF v_ausente THEN
        RAISE NOTICE '2. Marcado como ausente';
    ELSE
        RAISE NOTICE '2. FALHOU: devia estar ausente';
    END IF;

    -- 3. Fica no Registo de Atividades, com uma descrição própria
    SELECT descricao INTO v_texto FROM vw_registo_auditoria
     WHERE entidade_afetada = 'utilizador' AND id_entidade_afetada = v_conta
     ORDER BY id DESC LIMIT 1;
    RAISE NOTICE '3. Registo: "%" (esperado: Marcou ... como ausente)', v_texto;

    -- 4. Mudar outro campo não mexe no ausente
    PERFORM fn_utilizador_crud('UPDATE', v_conta, p_nome => 'Colaborador Teste Ausente 2');
    SELECT ausente INTO v_ausente FROM vw_utilizador WHERE id = v_conta;
    RAISE NOTICE '4. Depois de mudar o nome: ausente = % (esperado: true)', v_ausente;

    -- 5. De volta
    PERFORM fn_utilizador_crud('UPDATE', v_conta, p_ausente => FALSE);
    SELECT ausente INTO v_ausente FROM vw_utilizador WHERE id = v_conta;
    SELECT descricao INTO v_texto FROM vw_registo_auditoria
     WHERE entidade_afetada = 'utilizador' AND id_entidade_afetada = v_conta
     ORDER BY id DESC LIMIT 1;
    RAISE NOTICE '5. De volta: ausente = % (esperado: false); registo: "%"', v_ausente, v_texto;

    -- 6. Uma conta de clínica não pode ficar ausente: tem de dar erro
    SELECT id INTO v_clinica FROM vw_utilizador WHERE cargo = 'Cliente' ORDER BY id LIMIT 1;
    IF v_clinica IS NULL THEN
        RAISE NOTICE '6. Sem contas de clínica (corra o 07_dados_exemplo.sql): passo saltado';
    ELSE
        BEGIN
            PERFORM fn_utilizador_crud('UPDATE', v_clinica, p_ausente => TRUE);
            RAISE NOTICE '6. FALHOU: devia ter dado erro';
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE '6. Erro esperado: %', SQLERRM;
        END;
    END IF;

    -- 7. Quem está ausente não assume etapas: tem de dar erro
    PERFORM fn_utilizador_crud('UPDATE', v_conta, p_ausente => TRUE);
    SELECT id INTO v_etapa FROM etapa_trabalho WHERE data_inicio IS NULL ORDER BY id LIMIT 1;
    IF v_etapa IS NULL THEN
        RAISE NOTICE '7 a 9. Sem etapas por começar (corra o 07_dados_exemplo.sql): passos saltados';
    ELSE
        BEGIN
            CALL pr_iniciar_etapa(v_etapa, v_conta);
            RAISE NOTICE '7. FALHOU: devia ter dado erro';
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE '7. Assumir: erro esperado (código %, esperado 55000): %', SQLSTATE, SQLERRM;
        END;

        -- 8. Nem lhe atribuem etapas (é o que acontece ao concluir a etapa anterior com "outro")
        BEGIN
            PERFORM fn_etapa_trabalho_crud('UPDATE', v_etapa, p_responsavel_id => v_conta);
            RAISE NOTICE '8. FALHOU: devia ter dado erro';
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE '8. Atribuir: erro esperado (código %, esperado 55000): %', SQLSTATE, SQLERRM;
        END;

        -- 9. De volta, já lhe podem atribuir a etapa
        PERFORM fn_utilizador_crud('UPDATE', v_conta, p_ausente => FALSE);
        PERFORM fn_etapa_trabalho_crud('UPDATE', v_etapa, p_responsavel_id => v_conta);
        SELECT responsavel_id INTO v_resp FROM etapa_trabalho WHERE id = v_etapa;
        IF v_resp = v_conta THEN
            RAISE NOTICE '9. De volta: a etapa ficou atribuída';
        ELSE
            RAISE NOTICE '9. FALHOU: a etapa devia ter ficado atribuída';
        END IF;
    END IF;

    -- 10. Quem fica ausente ainda conclui a etapa que já tinha começado.
    -- Uma etapa que se pode começar: ainda não começou, a ordem já foi aceite
    -- e as etapas anteriores do mesmo trabalho estão todas concluídas.
    SELECT et.id INTO v_etapa
      FROM etapa_trabalho et
      JOIN trabalho t       ON t.id = et.trabalho_id
      JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id
      JOIN estado_ordem e   ON e.id = o.estado_ordem_id
     WHERE et.data_inicio IS NULL
       AND e.designacao IN ('Por iniciar', 'Em processamento', 'Em prova')
       AND NOT EXISTS (SELECT 1 FROM etapa_trabalho a
                        WHERE a.trabalho_id = et.trabalho_id
                          AND a.ordem < et.ordem
                          AND a.data_conclusao IS NULL)
     ORDER BY et.id LIMIT 1;
    IF v_etapa IS NULL THEN
        RAISE NOTICE '10. Sem etapas que se possam começar (corra o 07_dados_exemplo.sql): passo saltado';
    ELSE
        CALL pr_iniciar_etapa(v_etapa, v_conta);
        PERFORM fn_utilizador_crud('UPDATE', v_conta, p_ausente => TRUE);
        CALL pr_concluir_etapa(v_etapa, v_conta);
        SELECT data_conclusao INTO v_fim FROM etapa_trabalho WHERE id = v_etapa;
        IF v_fim IS NOT NULL THEN
            RAISE NOTICE '10. Ausente concluiu a etapa que já tinha';
        ELSE
            RAISE NOTICE '10. FALHOU: a etapa devia estar concluída';
        END IF;
    END IF;

    RAISE NOTICE 'Teste terminado sem problemas.';
END
$$;

-- Desfaz tudo o que o teste criou.
ROLLBACK;
