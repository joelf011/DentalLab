-- Teste da fatia Produção e Clientes: vista da carga de trabalho dos colaboradores
-- (vw_carga_colaborador, 02_vistas.sql) e procedimento de conclusão de etapa
-- (pr_concluir_etapa, 04_procedimentos.sql).
--
-- Como usar: abrir no Query Tool da BD abd_lab_cd (ou SQL Editor) e correr tudo (F5).
-- Os resultados aparecem no separador "Messages" (ou Logs/Notices).
-- No fim, tudo é desfeito (ROLLBACK): a BD fica exatamente como estava.
-- Precisa dos dados iniciais/exemplo (06_dados_iniciais.sql e 07_dados_exemplo.sql):
-- usa colaboradores ativos e uma etapa em curso, se existir.

-- Desfaz alguma transação que tenha ficado a meio neste separador (se não houver, só dá um aviso).
ROLLBACK;

BEGIN;

DO $$
DECLARE
    v_total_linhas integer;
    v_estado_teste text;
    v_etapa_id bigint;
    v_responsavel_id bigint;
    v_data_conclusao timestamptz;
BEGIN
    -- 1. Validar vista vw_carga_colaborador
    SELECT count(*) INTO v_total_linhas FROM vw_carga_colaborador;
    IF v_total_linhas = 0 THEN
        RAISE EXCEPTION 'vw_carga_colaborador não devolveu colaboradores ativos';
    END IF;
    RAISE NOTICE 'OK: vw_carga_colaborador devolveu % colaborador(es).', v_total_linhas;

    -- 2. Validar transição de estado para Ausente
    UPDATE utilizador SET ausente = true WHERE id = 2;
    SELECT estado INTO v_estado_teste FROM vw_carga_colaborador WHERE colaborador_id = 2;
    IF v_estado_teste IS DISTINCT FROM 'Ausente' THEN
        RAISE EXCEPTION 'Esperava estado Ausente para colaborador 2, mas veio %', v_estado_teste;
    END IF;
    RAISE NOTICE 'OK: estado Ausente validado para colaborador_id = 2.';

    -- 3. Validar procedimento pr_concluir_etapa se existir etapa em curso com responsável
    SELECT id, responsavel_id
      INTO v_etapa_id, v_responsavel_id
      FROM etapa_trabalho
     WHERE data_inicio IS NOT NULL
       AND data_conclusao IS NULL
       AND responsavel_id IS NOT NULL
     LIMIT 1;

    IF v_etapa_id IS NULL THEN
        RAISE NOTICE 'Aviso: sem etapas em curso com responsável para testar pr_concluir_etapa.';
    ELSE
        CALL pr_concluir_etapa(
            p_etapa_trabalho_id => v_etapa_id,
            p_utilizador_id     => v_responsavel_id,
            p_atribuicao        => 'livre',
            p_colaborador_id    => NULL,
            p_destino           => 'avancar'
        );

        SELECT data_conclusao
          INTO v_data_conclusao
          FROM etapa_trabalho
         WHERE id = v_etapa_id;

        IF v_data_conclusao IS NULL THEN
            RAISE EXCEPTION 'Falhou: data_conclusao continuou NULL na etapa %', v_etapa_id;
        END IF;

        RAISE NOTICE 'OK: pr_concluir_etapa concluiu a etapa % (revertida no ROLLBACK).', v_etapa_id;
    END IF;
END $$;

ROLLBACK;