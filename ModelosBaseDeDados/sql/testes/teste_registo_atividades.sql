-- Teste do tipo de ação do Registo de Atividades (coluna tipo_acao da vw_registo_auditoria, 02_vistas.sql).
--
-- Como usar: abrir no Query Tool da BD abd_lab_cd e correr tudo (F5).
-- Os resultados aparecem no separador "Messages".
-- No fim, tudo é desfeito (ROLLBACK): a BD fica exatamente como estava.
-- Precisa dos dados de exemplo (07_dados_exemplo.sql): usa a primeira ordem.

-- Desfaz alguma transação que tenha ficado a meio neste separador (se não houver, só dá um aviso).
ROLLBACK;

BEGIN;

DO $$
DECLARE
    v_admin   bigint;
    v_ordem   bigint;
    v_cliente bigint;
    v_tipo    text;
BEGIN
    SELECT id INTO v_admin FROM vw_utilizador WHERE cargo = 'Administrador' AND ativo ORDER BY id LIMIT 1;
    SELECT id INTO v_ordem FROM vw_ordem_trabalho ORDER BY id LIMIT 1;
    CALL pr_definir_utilizador(v_admin);

    -- 1. Criar uma clínica: Criação
    v_cliente := fn_cliente_crud('CREATE', NULL, p_nome => 'Clínica Teste Registo', p_nif => '999999990');
    SELECT tipo_acao INTO v_tipo FROM vw_registo_auditoria
     WHERE entidade_afetada = 'cliente' AND id_entidade_afetada = v_cliente ORDER BY id DESC LIMIT 1;
    RAISE NOTICE '1. Criar uma clínica: % (esperado: Criação)', v_tipo;

    -- 2. Mudar o telefone da clínica: Atualização
    PERFORM fn_cliente_crud('UPDATE', v_cliente, p_telefone => '232000000');
    SELECT tipo_acao INTO v_tipo FROM vw_registo_auditoria
     WHERE entidade_afetada = 'cliente' AND id_entidade_afetada = v_cliente ORDER BY id DESC LIMIT 1;
    RAISE NOTICE '2. Mudar o telefone: % (esperado: Atualização)', v_tipo;

    -- 3. A ordem muda de estado: Estado
    PERFORM fn_ordem_trabalho_crud('UPDATE', v_ordem,
        p_estado_ordem_id => (SELECT id FROM estado_ordem WHERE designacao = 'Concluído'));
    SELECT tipo_acao INTO v_tipo FROM vw_registo_auditoria
     WHERE entidade_afetada = 'ordem_trabalho' AND id_entidade_afetada = v_ordem ORDER BY id DESC LIMIT 1;
    RAISE NOTICE '3. Ordem concluída: % (esperado: Estado)', v_tipo;

    -- 4. Uma ordem concluída volta à produção: Reabertura
    PERFORM fn_ordem_trabalho_crud('UPDATE', v_ordem,
        p_estado_ordem_id => (SELECT id FROM estado_ordem WHERE designacao = 'Em processamento'));
    SELECT tipo_acao INTO v_tipo FROM vw_registo_auditoria
     WHERE entidade_afetada = 'ordem_trabalho' AND id_entidade_afetada = v_ordem ORDER BY id DESC LIMIT 1;
    RAISE NOTICE '4. Ordem concluída que volta à produção: % (esperado: Reabertura)', v_tipo;

    -- 5. Todas as linhas têm um tipo
    IF EXISTS (SELECT 1 FROM vw_registo_auditoria WHERE tipo_acao IS NULL) THEN
        RAISE NOTICE '5. FALHOU: há linhas sem tipo_acao';
    ELSE
        RAISE NOTICE '5. Todas as linhas têm tipo_acao';
    END IF;

    RAISE NOTICE 'Teste terminado sem problemas.';
END
$$;

-- Desfaz tudo o que o teste criou.
ROLLBACK;
