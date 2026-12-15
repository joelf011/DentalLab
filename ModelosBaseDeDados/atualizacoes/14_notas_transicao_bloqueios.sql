-- =====================================================================
-- Atualização 14 — notas de transição ligadas à etapa, "atribuir a mim" já iniciada
-- e bloqueios contra pedidos ao mesmo tempo
--   * comentario.etapa_trabalho_id (nova, no fim): a nota de transição fica ligada à etapa
--     concluída; vw_comentario ganha no fim etapa_trabalho_id e etapa (nome).
--   * fn_comentario_crud: parâmetro p_etapa_trabalho_id (a etapa tem de ser do mesmo trabalho).
--   * pr_concluir_etapa: parâmetro p_nota (a nota de transição, na mesma transação);
--     com atribuição 'eu' e destino 'avancar', a etapa seguinte fica logo iniciada.
--   * Bloqueios (FOR UPDATE) antes de verificar o estado, para dois pedidos ao mesmo tempo
--     não passarem os dois: pr_aceitar_ordem, pr_mudar_estado_ordem, pr_iniciar_etapa,
--     pr_concluir_etapa, fn_aprovar_utilizador e fn_decidir_alteracao_cliente.
--     O segundo pedido espera pelo primeiro e depois recebe o erro (a API responde 409).
--
-- Para quem já tem a BD criada com o script_completo.sql anterior (no PC ou no Supabase),
-- depois das atualizações anteriores (até à 13). Uma BD nova, criada com o
-- script_completo.sql atual, já tem tudo.
-- Correr uma só vez, inteiro (no pgAdmin: Query Tool → F5; no Supabase: SQL Editor → Run).
-- Depois, correr outra vez o permissoes/utilizador_api.sql.
-- =====================================================================

BEGIN;

-- comentario: a etapa da nota de transição (só em notas de um trabalho)
ALTER TABLE comentario ADD COLUMN IF NOT EXISTS etapa_trabalho_id BIGINT REFERENCES etapa_trabalho (id);
ALTER TABLE comentario DROP CONSTRAINT IF EXISTS ck_comentario_etapa;
ALTER TABLE comentario ADD CONSTRAINT ck_comentario_etapa CHECK (etapa_trabalho_id IS NULL OR trabalho_id IS NOT NULL);
CREATE INDEX IF NOT EXISTS ix_comentario_etapa ON comentario (etapa_trabalho_id);

CREATE OR REPLACE VIEW vw_comentario AS
SELECT c.id, c.ordem_trabalho_id, c.trabalho_id,
       c.utilizador_id,
       u.nome      AS autor,
       ca.designacao AS cargo_autor,
       c.conteudo, c.data_criacao, c.data_edicao,
       -- no fim (acrescentado depois): escrito pela clínica (true) ou pelo laboratório (false)
       ca.designacao = 'Cliente' AS da_clinica,
       -- no fim (atualização 14): nota de transição de uma etapa (id e nome da etapa concluída)
       c.etapa_trabalho_id,
       et.nome AS etapa
FROM comentario c
JOIN utilizador u ON u.id = c.utilizador_id
JOIN cargo ca     ON ca.id = u.cargo_id
LEFT JOIN etapa_trabalho et ON et.id = c.etapa_trabalho_id
WHERE c.eliminado_em IS NULL;

DROP FUNCTION IF EXISTS public.fn_comentario_crud(character varying, bigint, bigint, bigint, bigint, text);

CREATE OR REPLACE FUNCTION public.fn_comentario_crud(
    p_operacao          character varying,
    p_id                bigint,
    p_ordem_trabalho_id bigint  DEFAULT NULL,
    p_trabalho_id       bigint  DEFAULT NULL,
    p_utilizador_id     bigint  DEFAULT NULL,
    p_conteudo          text    DEFAULT NULL,
    p_etapa_trabalho_id bigint  DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    n          integer;
BEGIN
    IF v_operacao IN ('UPDATE', 'DELETE') THEN
        SELECT count(*) INTO n FROM comentario WHERE id = p_id AND eliminado_em IS NULL;
        IF n = 0 THEN
            RAISE EXCEPTION 'O comentário % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
    END IF;

    IF v_operacao IN ('CREATE', 'UPDATE') AND p_conteudo IS NOT NULL AND trim(p_conteudo) = '' THEN
        RAISE EXCEPTION 'O comentário não pode estar vazio';
    END IF;

    IF v_operacao = 'CREATE' THEN
        IF p_conteudo IS NULL OR p_utilizador_id IS NULL THEN
            RAISE EXCEPTION 'Tem de indicar o autor e o conteúdo do comentário';
        END IF;

        IF p_ordem_trabalho_id IS NOT NULL THEN
            SELECT count(*) INTO n FROM ordem_trabalho
            WHERE id = p_ordem_trabalho_id AND eliminado_em IS NULL;
            IF n = 0 THEN
                RAISE EXCEPTION 'A ordem de trabalho % não existe', p_ordem_trabalho_id
                    USING ERRCODE = 'no_data_found';
            END IF;
        END IF;

        IF p_trabalho_id IS NOT NULL THEN
            SELECT count(*) INTO n FROM trabalho WHERE id = p_trabalho_id AND eliminado_em IS NULL;
            IF n = 0 THEN
                RAISE EXCEPTION 'O trabalho % não existe', p_trabalho_id
                    USING ERRCODE = 'no_data_found';
            END IF;
        END IF;

        -- a etapa de uma nota de transição tem de ser do mesmo trabalho
        IF p_etapa_trabalho_id IS NOT NULL THEN
            SELECT count(*) INTO n FROM etapa_trabalho
            WHERE id = p_etapa_trabalho_id AND trabalho_id = p_trabalho_id;
            IF n = 0 THEN
                RAISE EXCEPTION 'A etapa % não é deste trabalho', p_etapa_trabalho_id;
            END IF;
        END IF;

        -- ordem ou trabalho, nunca os dois (regra ck_comentario_associacao da tabela)
        INSERT INTO comentario(ordem_trabalho_id, trabalho_id, utilizador_id, conteudo, etapa_trabalho_id)
        VALUES (p_ordem_trabalho_id, p_trabalho_id, p_utilizador_id, p_conteudo, p_etapa_trabalho_id)
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE comentario SET conteudo = COALESCE(p_conteudo, conteudo) WHERE id = p_id;
        v_id := p_id;

    ELSIF v_operacao = 'DELETE' THEN
        UPDATE comentario SET eliminado_em = now() WHERE id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    RETURN v_id;
END;
$BODY$;

CREATE OR REPLACE FUNCTION public.fn_aprovar_utilizador(
    p_id           bigint,
    p_aprovado_por bigint)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_conta utilizador%ROWTYPE;
BEGIN
    -- Bloqueia a conta até ao fim da transação (dois administradores a aprovar ao mesmo tempo:
    -- o segundo espera e depois vê-a aprovada)
    SELECT * INTO v_conta FROM utilizador WHERE id = p_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'O utilizador % não existe', p_id
            USING ERRCODE = 'no_data_found';
    END IF;
    IF v_conta.data_aprovacao IS NOT NULL THEN
        RAISE EXCEPTION 'Esta conta já está aprovada'
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
    IF NOT v_conta.ativo THEN
        RAISE EXCEPTION 'Esta conta está desativada; reative-a antes de a aprovar'
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    RETURN fn_utilizador_crud(p_operacao => 'UPDATE', p_id => p_id, p_aprovado_por => p_aprovado_por);
END;
$BODY$;

CREATE OR REPLACE FUNCTION public.fn_decidir_alteracao_cliente(
    p_id              bigint,
    p_decidido_por    bigint,
    p_aprovar         boolean,
    p_motivo_rejeicao text DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_pedido alteracao_cliente%ROWTYPE;
    n        integer;
BEGIN
    -- Bloqueia o pedido até ao fim da transação (aprovar e rejeitar ao mesmo tempo:
    -- o segundo espera e depois vê-o decidido)
    SELECT * INTO v_pedido FROM alteracao_cliente WHERE id = p_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'O pedido de alteração % não existe', p_id
            USING ERRCODE = 'no_data_found';
    END IF;
    IF v_pedido.estado <> 'pendente' THEN
        RAISE EXCEPTION 'O pedido de alteração % já foi decidido', p_id
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    SELECT count(*) INTO n
    FROM utilizador u
    JOIN cargo c ON c.id = u.cargo_id
    WHERE u.id = p_decidido_por AND c.designacao = 'Administrador' AND u.ativo;
    IF n = 0 THEN
        RAISE EXCEPTION 'Só um administrador ativo pode decidir pedidos de alteração';
    END IF;

    IF p_aprovar IS NULL THEN
        RAISE EXCEPTION 'Indique se o pedido é aprovado ou rejeitado';

    ELSIF p_aprovar THEN
        -- os campos a NULL ficam como estão (COALESCE da fn_cliente_crud); o NIF não muda
        PERFORM fn_cliente_crud(
            p_operacao         => 'UPDATE',
            p_id               => v_pedido.cliente_id,
            p_nome             => v_pedido.nome,
            p_morada_faturacao => v_pedido.morada_faturacao,
            p_email            => v_pedido.email,
            p_telefone         => v_pedido.telefone);

        UPDATE alteracao_cliente
        SET estado = 'aprovado', decidido_por = p_decidido_por, data_decisao = now()
        WHERE id = p_id;

    ELSE
        IF p_motivo_rejeicao IS NULL OR trim(p_motivo_rejeicao) = '' THEN
            RAISE EXCEPTION 'Tem de indicar o motivo da rejeição';
        END IF;

        UPDATE alteracao_cliente
        SET estado = 'rejeitado', decidido_por = p_decidido_por, data_decisao = now(),
            motivo_rejeicao = p_motivo_rejeicao
        WHERE id = p_id;
    END IF;

    RETURN p_id;
END;
$BODY$;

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

COMMIT;
