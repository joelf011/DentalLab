-- Teste da fatia Produção e Clientes: vista da carga de trabalho dos colaboradores
-- (vw_carga_colaborador, 02_vistas.sql) e procedimento de conclusão de etapa
-- (pr_concluir_etapa, 04_procedimentos.sql), com a nota de transição e "atribuir a mim".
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
    v_trabalho_id bigint;
    v_ordem integer;
    v_seguinte_id bigint;
    v_depois_id bigint;
    v_depois_resp bigint;
    v_depois_inicio timestamptz;
    v_nota_etapa text;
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

    -- Sem etapas em curso nos dados: começa-se uma (a primeira por fazer de um trabalho em produção
    -- que tenha pelo menos mais duas etapas depois dela), com um colaborador ativo
    IF v_etapa_id IS NULL THEN
        SELECT u.id INTO v_responsavel_id
          FROM utilizador u JOIN cargo ca ON ca.id = u.cargo_id
         WHERE ca.designacao = 'Colaborador' AND u.ativo
         ORDER BY u.id LIMIT 1;
        UPDATE utilizador SET ausente = false WHERE id = v_responsavel_id;
        SELECT et.id INTO v_etapa_id
          FROM etapa_trabalho et
          JOIN trabalho t       ON t.id = et.trabalho_id
          JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id
          JOIN estado_ordem e   ON e.id = o.estado_ordem_id
         WHERE e.designacao IN ('Por iniciar', 'Em processamento')
           AND et.data_inicio IS NULL AND et.data_conclusao IS NULL
           AND NOT EXISTS (SELECT 1 FROM etapa_trabalho a
                            WHERE a.trabalho_id = et.trabalho_id AND a.ordem < et.ordem
                              AND a.data_conclusao IS NULL)
           AND (SELECT count(*) FROM etapa_trabalho d
                 WHERE d.trabalho_id = et.trabalho_id AND d.ordem > et.ordem) >= 2
         ORDER BY et.id LIMIT 1;
        IF v_etapa_id IS NOT NULL THEN
            CALL pr_iniciar_etapa(v_etapa_id, v_responsavel_id);
        END IF;
    END IF;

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

        -- 4. "Atribuir a mim" com nota de transição: a pessoa inicia a etapa seguinte do mesmo
        --    trabalho e conclui-a com 'eu' e 'avancar'; a etapa a seguir fica logo iniciada por ela,
        --    e a nota fica ligada à etapa concluída.
        UPDATE utilizador SET ausente = false WHERE id = v_responsavel_id;
        SELECT trabalho_id, ordem INTO v_trabalho_id, v_ordem FROM etapa_trabalho WHERE id = v_etapa_id;
        SELECT id INTO v_seguinte_id FROM etapa_trabalho
         WHERE trabalho_id = v_trabalho_id AND ordem > v_ordem AND data_conclusao IS NULL
         ORDER BY ordem LIMIT 1;
        IF v_seguinte_id IS NULL THEN
            RAISE NOTICE 'Aviso: o trabalho não tem mais etapas para testar "atribuir a mim".';
        ELSE
            CALL pr_iniciar_etapa(v_seguinte_id, v_responsavel_id);
            CALL pr_concluir_etapa(
                p_etapa_trabalho_id => v_seguinte_id,
                p_utilizador_id     => v_responsavel_id,
                p_atribuicao        => 'eu',
                p_colaborador_id    => NULL,
                p_destino           => 'avancar',
                p_nota              => '  Nota de transição de teste  '
            );

            SELECT etapa INTO v_nota_etapa FROM vw_comentario
             WHERE etapa_trabalho_id = v_seguinte_id AND conteudo = 'Nota de transição de teste';
            IF v_nota_etapa IS NULL THEN
                RAISE EXCEPTION 'Falhou: a nota de transição não ficou ligada à etapa %', v_seguinte_id;
            END IF;
            RAISE NOTICE 'OK: a nota de transição ficou ligada à etapa "%".', v_nota_etapa;

            SELECT id, responsavel_id, data_inicio INTO v_depois_id, v_depois_resp, v_depois_inicio
              FROM etapa_trabalho
             WHERE trabalho_id = v_trabalho_id AND data_conclusao IS NULL
             ORDER BY ordem LIMIT 1;
            IF v_depois_id IS NULL THEN
                RAISE NOTICE 'Aviso: não há etapa seguinte para ver se ficou iniciada.';
            ELSIF v_depois_resp IS DISTINCT FROM v_responsavel_id OR v_depois_inicio IS NULL THEN
                RAISE EXCEPTION 'Falhou: com "eu" a etapa % devia ficar iniciada por % (ficou %, início %)',
                    v_depois_id, v_responsavel_id, v_depois_resp, v_depois_inicio;
            ELSE
                RAISE NOTICE 'OK: com "atribuir a mim" a etapa % ficou logo iniciada.', v_depois_id;
            END IF;
        END IF;
    END IF;
END $$;

ROLLBACK;