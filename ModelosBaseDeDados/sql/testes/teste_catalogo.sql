-- Testa o catálogo inicial e a natureza das encomendas numa base criada pelo script_completo.sql.
-- A natureza (FISICO ou DIGITAL) é da ordem; o tipo de trabalho só tem as etapas.
BEGIN;

-- Conferir as sequências do catálogo inicial através das vistas usadas pela API.
DO $$
DECLARE
    v_grupo record;
    v_nome text;
    v_etapas text[];
BEGIN
    FOR v_grupo IN
        SELECT * FROM (VALUES
            (ARRAY['Coroa', 'Ponte', 'Faceta', 'Onlay / Inlay'],
             ARRAY['Receção', 'Análise Técnica', 'Enceramento', 'Fundição / Fresagem',
                   'Acabamento', 'Controlo de Qualidade', 'Embalagem / Expedição']),
            (ARRAY['Guia Cirúrgico', 'Planeamento Digital DSD', 'Mock-up Digital'],
             ARRAY['Receção de Ficheiros', 'Modelação CAD', 'Revisão / Aprovação',
                   'Fresagem', 'Acabamento Digital', 'Expedição']),
            (ARRAY['Prótese Parcial Removível', 'Prótese Total'],
             ARRAY['Receção', 'Gesso', 'Estrutura Metálica', 'Montagem de Dentes',
                   'Prova', 'Acabamento', 'Expedição'])
        ) AS grupos(tipos, etapas)
    LOOP
        FOREACH v_nome IN ARRAY v_grupo.tipos LOOP
            SELECT array_agg(e.nome ORDER BY e.ordem) INTO v_etapas
            FROM vw_tipo_trabalho t JOIN vw_etapa_tipo_trabalho e ON e.tipo_trabalho_id = t.id
            WHERE t.nome = v_nome AND t.ativo;
            IF v_etapas IS DISTINCT FROM v_grupo.etapas THEN
                RAISE EXCEPTION 'Tipo ou etapas incorretos para %: %', v_nome, v_etapas;
            END IF;
        END LOOP;
    END LOOP;
    RAISE NOTICE '1. Catálogo inicial: tipos e etapas certos';
END;
$$;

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

    -- 2. O tipo de trabalho cria-se, altera-se e desativa-se sem natureza
    v_tipo := fn_tipo_trabalho_crud('CREATE', NULL, p_nome => 'Tipo de teste do catálogo');
    PERFORM fn_tipo_trabalho_crud('UPDATE', v_tipo, p_nome => 'Tipo de teste revisto',
                                  p_descricao => 'Descrição revista', p_ativo => TRUE);
    IF (SELECT nome FROM vw_tipo_trabalho WHERE id = v_tipo) IS DISTINCT FROM 'Tipo de teste revisto' THEN
        RAISE EXCEPTION 'O tipo devia ter o nome novo';
    END IF;
    RAISE NOTICE '2. Tipo de trabalho criado e alterado sem natureza';

    v_cliente := fn_registar_clinica('Clínica Teste Natureza', '509990121',
                                    'Rua do Teste, Viseu', NULL, 'natureza@teste.pt', 'HASH');
    SELECT id INTO STRICT v_clinica FROM utilizador WHERE cliente_id = v_cliente;
    PERFORM fn_aprovar_utilizador(v_clinica, v_admin);
    CALL pr_definir_utilizador(v_clinica);

    -- 3. Sem natureza, a encomenda não se cria
    BEGIN
        PERFORM fn_ordem_trabalho_crud('CREATE', NULL,
            p_cliente_id => v_cliente, p_criado_por => v_clinica,
            p_nome_medico_responsavel => 'Dr. Teste');
        RAISE EXCEPTION 'Uma ordem sem natureza foi aceite';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM NOT LIKE 'Tem de indicar a natureza%' THEN
            RAISE;
        END IF;
    END;

    -- 4. Uma natureza que não é FISICO nem DIGITAL não é aceite
    BEGIN
        PERFORM fn_ordem_trabalho_crud('CREATE', NULL,
            p_cliente_id => v_cliente, p_criado_por => v_clinica,
            p_nome_medico_responsavel => 'Dr. Teste', p_natureza => 'INVALIDA');
        RAISE EXCEPTION 'Uma natureza inválida foi aceite';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;
    RAISE NOTICE '3-4. Ordem sem natureza ou com natureza inválida: recusada';

    -- 5. A natureza grava-se em maiúsculas e os trabalhos têm a da sua ordem
    v_ordem := fn_ordem_trabalho_crud('CREATE', NULL,
        p_cliente_id => v_cliente, p_criado_por => v_clinica,
        p_nome_medico_responsavel => 'Dr. Teste', p_nome_paciente => 'Paciente Teste',
        p_natureza => 'digital');
    PERFORM fn_trabalho_crud('CREATE', NULL, v_ordem, v_tipo, p_dentes => ARRAY[11]::smallint[]);
    v_trabalho := fn_trabalho_crud('CREATE', NULL, v_ordem, v_tipo, 'A2', ARRAY[21]::smallint[]);
    IF (SELECT natureza FROM vw_ordem_trabalho WHERE id = v_ordem) IS DISTINCT FROM 'DIGITAL' THEN
        RAISE EXCEPTION 'A ordem devia ficar DIGITAL';
    END IF;
    IF EXISTS (SELECT 1 FROM vw_trabalho WHERE ordem_trabalho_id = v_ordem
               AND natureza IS DISTINCT FROM 'DIGITAL') THEN
        RAISE EXCEPTION 'Os trabalhos deviam ter a natureza da ordem (DIGITAL)';
    END IF;
    RAISE NOTICE '5. Ordem DIGITAL: os seus trabalhos são DIGITAL';

    -- 6. Alterar outro campo mantém a natureza; mudá-la muda a de todos os trabalhos
    CALL pr_definir_utilizador(v_admin);
    PERFORM fn_trabalho_crud('UPDATE', v_trabalho, p_cor => 'A3');
    PERFORM fn_ordem_trabalho_crud('UPDATE', v_ordem, p_observacoes => 'Sem natureza');
    IF (SELECT natureza FROM vw_ordem_trabalho WHERE id = v_ordem) IS DISTINCT FROM 'DIGITAL' THEN
        RAISE EXCEPTION 'Uma alteração sem natureza devia manter DIGITAL';
    END IF;
    PERFORM fn_ordem_trabalho_crud('UPDATE', v_ordem, p_natureza => 'FISICO');
    IF EXISTS (SELECT 1 FROM vw_trabalho WHERE ordem_trabalho_id = v_ordem
               AND natureza IS DISTINCT FROM 'FISICO') THEN
        RAISE EXCEPTION 'Os trabalhos deviam passar a FISICO com a ordem';
    END IF;
    RAISE NOTICE '6. Mudar a natureza da ordem muda a dos seus trabalhos';

    -- 7. DELETE desativa o tipo
    PERFORM fn_tipo_trabalho_crud('DELETE', v_tipo);
    IF (SELECT ativo FROM vw_tipo_trabalho WHERE id = v_tipo) IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'O DELETE devia desativar o tipo';
    END IF;
    RAISE NOTICE '7. DELETE desativa o tipo de trabalho';
END;
$$;

ROLLBACK;
