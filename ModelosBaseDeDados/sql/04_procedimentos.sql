-- =====================================================================
-- ABD — Lab CD (DentalLab) — 04. Procedimentos (PL/pgSQL)
--
-- Diferença entre função e procedimento:
--   * uma FUNÇÃO devolve um valor e chama-se com SELECT (ex.: SELECT fn_cliente_crud(...));
--   * um PROCEDIMENTO não devolve nada e chama-se com CALL (ex.: CALL pr_aceitar_ordem(...)).
-- Os procedimentos abaixo são "ações" do dia a dia do laboratório. Por dentro
-- reaproveitam as funções CRUD (03_funcoes.sql), para valerem as mesmas validações.
--
-- Correr depois de 03_funcoes.sql.
-- Erros: seguem a regra dos códigos explicada no início do 03_funcoes.sql.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Utilizador atual (usado pela auditoria)
-- ---------------------------------------------------------------------

-- Guarda quem está a fazer as alterações, para o trigger de auditoria
-- (05_triggers.sql) registar o utilizador em registo_auditoria.
-- O valor só dura até ao fim da transação (terceiro parâmetro do set_config = TRUE).
-- Exemplo:
--   BEGIN;
--   CALL pr_definir_utilizador(1);
--   SELECT fn_cliente_crud('DELETE', 3);   -- fica registado como feito pelo utilizador 1
--   COMMIT;
CREATE OR REPLACE PROCEDURE public.pr_definir_utilizador(
    p_utilizador_id bigint)
LANGUAGE 'plpgsql'
AS $BODY$
BEGIN
    PERFORM set_config('app.utilizador_id', COALESCE(p_utilizador_id::text, ''), TRUE);
END;
$BODY$;


-- ---------------------------------------------------------------------
-- Ordens de trabalho
-- ---------------------------------------------------------------------

-- Muda o estado de uma ordem, indicando o estado pelo nome (ex.: 'Em espera').
-- O motivo é obrigatório nos estados "Em espera" e "Rejeitado".
-- As datas (início, conclusão, entrega) e a notificação à clínica são tratadas
-- pelos triggers da tabela ordem_trabalho.
CREATE OR REPLACE PROCEDURE public.pr_mudar_estado_ordem(
    p_ordem_id      bigint,
    p_utilizador_id bigint,
    p_estado        character varying,
    p_motivo        text DEFAULT NULL)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_estado_id    bigint;
    v_estado_atual character varying;
    v_valido       boolean;
BEGIN
    -- Bloqueia a ordem até ao fim da transação: se duas pessoas mudarem a mesma ordem ao mesmo
    -- tempo, a segunda espera pela primeira e depois já vê o estado novo (e recebe o erro certo).
    PERFORM 1 FROM ordem_trabalho WHERE id = p_ordem_id FOR UPDATE;

    SELECT id INTO v_estado_id FROM estado_ordem WHERE designacao = p_estado;
    IF v_estado_id IS NULL THEN
        RAISE EXCEPTION 'O estado "%" não existe', p_estado;
    END IF;

    SELECT e.designacao INTO v_estado_atual
    FROM ordem_trabalho o
    JOIN estado_ordem e ON e.id = o.estado_ordem_id
    WHERE o.id = p_ordem_id AND o.eliminado_em IS NULL;

    IF v_estado_atual IS NULL THEN
        RAISE EXCEPTION 'A ordem de trabalho % não existe', p_ordem_id
            USING ERRCODE = 'no_data_found';
    END IF;

    -- só as mudanças que fazem sentido; "Por iniciar" vem do pr_aceitar_ordem
    -- e as mudanças automáticas das etapas são feitas pelos triggers (UPDATE direto)
    v_valido := CASE v_estado_atual
        WHEN 'Em avaliação'     THEN p_estado = 'Rejeitado'
        WHEN 'Por iniciar'      THEN p_estado IN ('Em processamento', 'Em espera')
        WHEN 'Em processamento' THEN p_estado IN ('Em espera', 'Em prova', 'Concluído')
        WHEN 'Em espera'        THEN p_estado IN ('Por iniciar', 'Em processamento')
        WHEN 'Em prova'         THEN p_estado = 'Em processamento'
        WHEN 'Concluído'        THEN p_estado = 'Entregue'
        ELSE FALSE
    END;

    IF NOT v_valido THEN
        RAISE EXCEPTION 'Não é possível mudar a ordem de "%" para "%"', v_estado_atual, p_estado
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    IF p_estado IN ('Em espera', 'Rejeitado') AND (p_motivo IS NULL OR trim(p_motivo) = '') THEN
        RAISE EXCEPTION 'Tem de indicar o motivo para o estado "%"', p_estado;
    END IF;

    CALL pr_definir_utilizador(p_utilizador_id);

    -- a fn_ordem_trabalho_crud confirma que a ordem existe e não foi eliminada
    PERFORM fn_ordem_trabalho_crud(
        p_operacao        => 'UPDATE',
        p_id              => p_ordem_id,
        p_estado_ordem_id => v_estado_id,
        p_motivo_espera   => CASE WHEN p_estado = 'Em espera' THEN p_motivo END,
        p_motivo_rejeicao => CASE WHEN p_estado = 'Rejeitado' THEN p_motivo END);
END;
$BODY$;


-- O laboratório aceita uma ordem que está "Em avaliação": fica "Por iniciar",
-- com o prazo de entrega e quem a aceitou (a data de aceitação é preenchida
-- pela fn_ordem_trabalho_crud).
CREATE OR REPLACE PROCEDURE public.pr_aceitar_ordem(
    p_ordem_id   bigint,
    p_aceite_por bigint,
    p_prazo      date)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_estado character varying;
BEGIN
    -- Bloqueia a ordem até ao fim da transação: se duas pessoas aceitarem a mesma ordem ao mesmo
    -- tempo, a segunda espera pela primeira e depois já vê o estado novo (e recebe o erro certo).
    PERFORM 1 FROM ordem_trabalho WHERE id = p_ordem_id FOR UPDATE;

    SELECT e.designacao INTO v_estado
    FROM ordem_trabalho o
    JOIN estado_ordem e ON e.id = o.estado_ordem_id
    WHERE o.id = p_ordem_id AND o.eliminado_em IS NULL;

    IF v_estado IS NULL THEN
        RAISE EXCEPTION 'A ordem de trabalho % não existe', p_ordem_id
            USING ERRCODE = 'no_data_found';
    END IF;
    IF v_estado <> 'Em avaliação' THEN
        RAISE EXCEPTION 'Só se aceitam ordens "Em avaliação" (esta está "%")', v_estado
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
    IF p_prazo IS NULL OR p_prazo < current_date THEN
        RAISE EXCEPTION 'Tem de indicar um prazo de entrega a partir de hoje';
    END IF;

    CALL pr_definir_utilizador(p_aceite_por);

    -- a fn_ordem_trabalho_crud confirma que quem aceita é do laboratório e está ativo
    PERFORM fn_ordem_trabalho_crud(
        p_operacao        => 'UPDATE',
        p_id              => p_ordem_id,
        p_estado_ordem_id => (SELECT id FROM estado_ordem WHERE designacao = 'Por iniciar'),
        p_aceite_por      => p_aceite_por,
        p_prazo_entrega   => p_prazo);
END;
$BODY$;


-- Reabre um trabalho cuja ordem já está "Concluído" ou "Entregue" (ex.: a clínica
-- devolveu-o para corrigir). Tudo numa só transação:
--   * a ordem volta a "Em processamento", com o prazo novo, e perde as datas de
--     conclusão e de entrega (voltam a ser preenchidas quando acabar outra vez);
--   * cada etapa de p_etapas (ids de etapa_trabalho deste trabalho) repete-se:
--     é criada uma etapa nova no fim do trabalho, por iniciar, com o mesmo nome;
--   * o motivo fica como nota interna do trabalho.
-- Quando as etapas novas forem concluídas, o trigger trg_etapa_trabalho_atualizar_ordem
-- passa a ordem outra vez para "Concluído".
CREATE OR REPLACE PROCEDURE public.pr_reabrir_trabalho(
    p_trabalho_id   bigint,
    p_utilizador_id bigint,
    p_motivo        text,
    p_prazo_entrega date,
    p_etapas        bigint[])
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_ordem_id bigint;
    v_estado   character varying;
    v_etapa    etapa_trabalho%ROWTYPE;
    i          integer;
    n          integer;
BEGIN
    SELECT o.id, e.designacao INTO v_ordem_id, v_estado
    FROM trabalho t
    JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id AND o.eliminado_em IS NULL
    JOIN estado_ordem e   ON e.id = o.estado_ordem_id
    WHERE t.id = p_trabalho_id AND t.eliminado_em IS NULL
    FOR UPDATE OF o;

    IF v_ordem_id IS NULL THEN
        RAISE EXCEPTION 'O trabalho % não existe', p_trabalho_id
            USING ERRCODE = 'no_data_found';
    END IF;
    IF v_estado NOT IN ('Concluído', 'Entregue') THEN
        RAISE EXCEPTION 'Só se reabrem trabalhos de ordens concluídas ou entregues (esta está "%")', v_estado
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    SELECT count(*) INTO n FROM utilizador
    WHERE id = p_utilizador_id AND ativo AND cliente_id IS NULL;
    IF n = 0 THEN
        RAISE EXCEPTION 'O trabalho só pode ser reaberto por um utilizador ativo do laboratório';
    END IF;

    IF p_motivo IS NULL OR trim(p_motivo) = '' THEN
        RAISE EXCEPTION 'Tem de indicar o motivo da reabertura';
    END IF;
    IF p_prazo_entrega IS NULL OR p_prazo_entrega < current_date THEN
        RAISE EXCEPTION 'Tem de indicar um prazo de entrega a partir de hoje';
    END IF;
    IF p_etapas IS NULL OR array_length(p_etapas, 1) IS NULL THEN
        RAISE EXCEPTION 'Tem de indicar pelo menos uma etapa a repetir';
    END IF;

    CALL pr_definir_utilizador(p_utilizador_id);

    -- a ordem volta a produção com o prazo novo
    PERFORM fn_ordem_trabalho_crud(
        p_operacao        => 'UPDATE',
        p_id              => v_ordem_id,
        p_estado_ordem_id => (SELECT id FROM estado_ordem WHERE designacao = 'Em processamento'),
        p_prazo_entrega   => p_prazo_entrega);

    -- a fn_ordem_trabalho_crud não apaga datas (NULL quer dizer "fica como está")
    UPDATE ordem_trabalho
    SET data_conclusao = NULL,
        data_entrega   = NULL
    WHERE id = v_ordem_id;

    -- as etapas a repetir, pela ordem em que vêm na lista
    FOR i IN 1..array_length(p_etapas, 1) LOOP
        SELECT * INTO v_etapa FROM etapa_trabalho
        WHERE id = p_etapas[i] AND trabalho_id = p_trabalho_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'A etapa % não pertence ao trabalho %', p_etapas[i], p_trabalho_id;
        END IF;

        -- sem p_ordem, a fn_etapa_trabalho_crud põe a etapa a seguir à última
        PERFORM fn_etapa_trabalho_crud(
            p_operacao    => 'CREATE',
            p_id          => NULL,
            p_trabalho_id => p_trabalho_id,
            p_etapa_id    => v_etapa.etapa_id,
            p_nome        => v_etapa.nome);
    END LOOP;

    -- o motivo fica como nota interna do trabalho (só o laboratório a vê)
    PERFORM fn_comentario_crud(
        p_operacao      => 'CREATE',
        p_id            => NULL,
        p_trabalho_id   => p_trabalho_id,
        p_utilizador_id => p_utilizador_id,
        p_conteudo      => 'Trabalho reaberto: ' || trim(p_motivo));
END;
$BODY$;


-- ---------------------------------------------------------------------
-- Tipos de trabalho
-- ---------------------------------------------------------------------

-- Define (ou redefine) a lista ordenada de etapas de um tipo de trabalho.
-- p_etapas é a lista de ids da tabela etapa, pela ordem em que se fazem
-- (a mesma etapa pode repetir-se, ex.: duas provas).
-- A lista anterior é apagada e substituída. Os trabalhos já criados não mudam,
-- porque guardam a sua própria cópia em etapa_trabalho.
CREATE OR REPLACE PROCEDURE public.pr_definir_etapas_tipo_trabalho(
    p_tipo_trabalho_id bigint,
    p_etapas           bigint[])
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    n integer;
    i integer;
BEGIN
    SELECT count(*) INTO n FROM tipo_trabalho WHERE id = p_tipo_trabalho_id;
    IF n = 0 THEN
        RAISE EXCEPTION 'O tipo de trabalho % não existe', p_tipo_trabalho_id
            USING ERRCODE = 'no_data_found';
    END IF;

    IF p_etapas IS NULL OR array_length(p_etapas, 1) IS NULL THEN
        RAISE EXCEPTION 'Tem de indicar pelo menos uma etapa';
    END IF;

    DELETE FROM etapa_tipo_trabalho WHERE tipo_trabalho_id = p_tipo_trabalho_id;

    FOR i IN 1..array_length(p_etapas, 1) LOOP
        SELECT count(*) INTO n FROM etapa WHERE id = p_etapas[i] AND ativa;
        IF n = 0 THEN
            RAISE EXCEPTION 'A etapa % não existe ou está inativa', p_etapas[i];
        END IF;

        INSERT INTO etapa_tipo_trabalho(tipo_trabalho_id, ordem, etapa_id)
        VALUES (p_tipo_trabalho_id, i, p_etapas[i]);
    END LOOP;
END;
$BODY$;


-- ---------------------------------------------------------------------
-- Etapas de cada trabalho (produção)
-- ---------------------------------------------------------------------

-- Um colaborador começa uma etapa: fica responsável por ela e a data de início é agora.
-- O trigger trg_etapa_trabalho_validar_inicio impede começar uma etapa
-- antes de as anteriores estarem concluídas.
CREATE OR REPLACE PROCEDURE public.pr_iniciar_etapa(
    p_etapa_trabalho_id bigint,
    p_responsavel_id    bigint)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_inicio timestamptz;
    n        integer;
BEGIN
    -- Bloqueia a etapa até ao fim da transação: se duas pessoas a assumirem ao mesmo tempo,
    -- a segunda espera pela primeira e depois já a vê iniciada (e recebe o erro).
    PERFORM 1 FROM etapa_trabalho WHERE id = p_etapa_trabalho_id FOR UPDATE;

    SELECT count(*), max(data_inicio) INTO n, v_inicio
    FROM etapa_trabalho WHERE id = p_etapa_trabalho_id;
    IF n = 0 THEN
        RAISE EXCEPTION 'A etapa de trabalho % não existe', p_etapa_trabalho_id
            USING ERRCODE = 'no_data_found';
    END IF;
    IF v_inicio IS NOT NULL THEN
        RAISE EXCEPTION 'Esta etapa já foi iniciada'
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    CALL pr_definir_utilizador(p_responsavel_id);

    -- a fn_etapa_trabalho_crud confirma que o responsável é do laboratório e está ativo
    PERFORM fn_etapa_trabalho_crud(
        p_operacao       => 'UPDATE',
        p_id             => p_etapa_trabalho_id,
        p_responsavel_id => p_responsavel_id,
        p_data_inicio    => now());
END;
$BODY$;


-- O responsável dá a etapa por concluída. Só se concluem etapas já iniciadas.
-- Suporta atribuição da próxima etapa ('livre', 'eu', 'outro') e destino ('avancar', 'prova').
-- Com 'eu' e 'avancar', a etapa seguinte fica logo iniciada por quem concluiu (não é preciso assumi-la).
-- p_nota: nota de transição (opcional), guardada como nota interna do trabalho, ligada à etapa concluída.
DROP PROCEDURE IF EXISTS public.pr_concluir_etapa(bigint, bigint);
DROP PROCEDURE IF EXISTS public.pr_concluir_etapa(bigint, bigint, character varying, bigint, character varying);

CREATE OR REPLACE PROCEDURE public.pr_concluir_etapa(
    IN p_etapa_trabalho_id bigint,
    IN p_utilizador_id bigint,
    IN p_atribuicao character varying DEFAULT 'livre',
    IN p_colaborador_id bigint DEFAULT NULL,
    IN p_destino character varying DEFAULT 'avancar',
    IN p_nota text DEFAULT NULL
)
LANGUAGE plpgsql
AS $procedure$
DECLARE
    v_etapa etapa_trabalho%ROWTYPE;
    v_ordem_trabalho_id bigint;
    v_cargo_designacao character varying;
    v_seguinte_id bigint;
    v_novo_responsavel_id bigint;
BEGIN
    -- 1. Verificar se a etapa existe e obter o seu estado atual.
    --    FOR UPDATE: bloqueia a etapa até ao fim da transação (concluir duas vezes ao mesmo tempo:
    --    o segundo pedido espera e depois já a vê concluída).
    SELECT *
      INTO v_etapa
      FROM etapa_trabalho
     WHERE id = p_etapa_trabalho_id
       FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'A etapa de trabalho % não existe', p_etapa_trabalho_id
            USING ERRCODE = 'no_data_found';
    END IF;

    -- 2. Verificar se já foi iniciada e ainda não foi concluída
    IF v_etapa.data_inicio IS NULL THEN
        RAISE EXCEPTION 'A etapa "%" ainda não foi iniciada', v_etapa.nome
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    IF v_etapa.data_conclusao IS NOT NULL THEN
        RAISE EXCEPTION 'A etapa "%" já está concluída', v_etapa.nome
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    -- 3. Obter a ordem do trabalho e o cargo de quem está a concluir
    SELECT t.ordem_trabalho_id
      INTO v_ordem_trabalho_id
      FROM trabalho t
     WHERE t.id = v_etapa.trabalho_id;

    SELECT c.designacao
      INTO v_cargo_designacao
      FROM utilizador u
      LEFT JOIN cargo c ON c.id = u.cargo_id
     WHERE u.id = p_utilizador_id;

    -- 4. Só quem assumiu a etapa (ou um Administrador) a pode concluir
    IF COALESCE(v_cargo_designacao, '') <> 'Administrador'
       AND v_etapa.responsavel_id IS DISTINCT FROM p_utilizador_id THEN
        RAISE EXCEPTION 'Só quem assumiu a etapa a pode concluir'
            USING ERRCODE = '42501';
    END IF;

    -- 5. Validar parâmetros de atribuição e destino
    IF p_atribuicao IS NULL OR p_atribuicao NOT IN ('livre', 'eu', 'outro') THEN
        RAISE EXCEPTION 'Atribuição inválida: %', COALESCE(p_atribuicao, 'NULL')
            USING ERRCODE = '22023';
    END IF;

    IF p_atribuicao = 'outro' AND p_colaborador_id IS NULL THEN
        RAISE EXCEPTION 'Indique o colaborador_id de quem fica com a etapa seguinte'
            USING ERRCODE = '22023';
    END IF;

    IF p_destino IS NULL OR p_destino NOT IN ('avancar', 'prova') THEN
        RAISE EXCEPTION 'Destino inválido: %', COALESCE(p_destino, 'NULL')
            USING ERRCODE = '22023';
    END IF;

    -- 6. Definir utilizador da sessão para auditoria/triggers e concluir etapa atual
    CALL pr_definir_utilizador(p_utilizador_id);

    PERFORM fn_etapa_trabalho_crud(
        p_operacao       => 'UPDATE',
        p_id             => p_etapa_trabalho_id,
        p_data_conclusao => now()
    );

    -- 6b. A nota de transição (se vier) fica como nota interna do trabalho, ligada à etapa concluída
    IF p_nota IS NOT NULL AND trim(p_nota) <> '' THEN
        PERFORM fn_comentario_crud(
            p_operacao          => 'CREATE',
            p_id                => NULL,
            p_trabalho_id       => v_etapa.trabalho_id,
            p_utilizador_id     => p_utilizador_id,
            p_conteudo          => trim(p_nota),
            p_etapa_trabalho_id => p_etapa_trabalho_id
        );
    END IF;

    -- 7. Se não ficar 'livre', atribuir a próxima etapa por concluir do mesmo trabalho
    IF p_atribuicao <> 'livre' THEN
        SELECT id
          INTO v_seguinte_id
          FROM etapa_trabalho
         WHERE trabalho_id = v_etapa.trabalho_id
           AND ordem > v_etapa.ordem
           AND data_conclusao IS NULL
         ORDER BY ordem ASC
         LIMIT 1;

        IF v_seguinte_id IS NOT NULL THEN
            v_novo_responsavel_id := CASE
                WHEN p_atribuicao = 'eu' THEN p_utilizador_id
                ELSE p_colaborador_id
            END;

            -- fn_etapa_trabalho_crud confirma que o responsável é do laboratório e está ativo.
            -- Com 'eu' e 'avancar', a etapa seguinte fica logo iniciada (como no pr_iniciar_etapa);
            -- o trigger trg_etapa_trabalho_validar_inicio confirma que a anterior está concluída.
            -- Com 'outro', ou se vai à prova, fica só atribuída (a pessoa inicia-a quando puder).
            PERFORM fn_etapa_trabalho_crud(
                p_operacao       => 'UPDATE',
                p_id             => v_seguinte_id,
                p_responsavel_id => v_novo_responsavel_id,
                p_data_inicio    => CASE
                    WHEN p_atribuicao = 'eu' AND p_destino = 'avancar' THEN now()
                END
            );
        END IF;
    END IF;

    -- 8. Se o destino for 'prova', mudar o estado da ordem para 'Em prova'
    IF p_destino = 'prova' THEN
        CALL pr_mudar_estado_ordem(v_ordem_trabalho_id, p_utilizador_id, 'Em prova');
    END IF;
END;
$procedure$;

-- ---------------------------------------------------------------------
-- Notificações
-- ---------------------------------------------------------------------

-- Marca como lidas as notificações de um utilizador.
-- Com p_notificacao_id marca só essa; sem ele (NULL) marca todas as que estão por ler.
CREATE OR REPLACE PROCEDURE public.pr_marcar_notificacoes_lidas(
    p_utilizador_id  bigint,
    p_notificacao_id bigint DEFAULT NULL)
LANGUAGE 'plpgsql'
AS $BODY$
BEGIN
    UPDATE notificacao
    SET data_leitura = now()
    WHERE utilizador_id = p_utilizador_id
      AND data_leitura IS NULL
      AND (p_notificacao_id IS NULL OR id = p_notificacao_id);
END;
$BODY$;
