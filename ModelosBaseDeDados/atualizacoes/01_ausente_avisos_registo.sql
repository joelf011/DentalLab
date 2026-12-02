-- =====================================================================
-- Atualização 01 — colaborador ausente, aviso de mensagem nova e tipo de ação no Registo de Atividades
--
-- Para quem já tem a BD criada com o script_completo.sql anterior (no PC ou no Supabase).
-- Uma BD nova, criada com o script_completo.sql atual, já tem tudo: não precisa disto.
-- Correr uma só vez, inteiro (no pgAdmin: Query Tool → F5; no Supabase: SQL Editor → Run).
-- Se der erro, não fica nada a meio (está tudo dentro de BEGIN ... COMMIT).
-- =====================================================================

BEGIN;

-- 1. Colaborador ausente: coluna nova, na vista e na função
ALTER TABLE utilizador ADD COLUMN IF NOT EXISTS ausente BOOLEAN NOT NULL DEFAULT FALSE;

CREATE OR REPLACE VIEW vw_utilizador AS
SELECT u.id, u.nome, u.email,
       c.designacao AS cargo,
       cl.nome      AS cliente,
       u.password_temporaria, u.ativo,
       u.aprovado_por, u.data_aprovacao, u.criado_em,
       u.cargo_id, u.cliente_id,
       u.ausente
FROM utilizador u
JOIN cargo c         ON c.id = u.cargo_id
LEFT JOIN cliente cl ON cl.id = u.cliente_id;

-- A função ganhou o parâmetro p_ausente: apaga-se a antiga antes de criar a nova
DROP FUNCTION IF EXISTS public.fn_utilizador_crud(
    character varying, bigint, bigint, bigint, character varying, character varying,
    character varying, boolean, boolean, bigint);

CREATE OR REPLACE FUNCTION public.fn_utilizador_crud(
    p_operacao            character varying,
    p_id                  bigint,
    p_cargo_id            bigint            DEFAULT NULL,
    p_cliente_id          bigint            DEFAULT NULL,
    p_nome                character varying DEFAULT NULL,
    p_email               character varying DEFAULT NULL,
    p_password_hash       character varying DEFAULT NULL,
    p_password_temporaria boolean           DEFAULT NULL,
    p_ativo               boolean           DEFAULT NULL,
    p_aprovado_por        bigint            DEFAULT NULL,
    p_ausente             boolean           DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    v_cargo    character varying;
    v_cliente  bigint;
    n          integer;
BEGIN
    IF v_operacao IN ('UPDATE', 'DELETE') THEN
        SELECT count(*) INTO n FROM utilizador WHERE id = p_id;
        IF n = 0 THEN
            RAISE EXCEPTION 'O utilizador % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
    END IF;

    IF v_operacao IN ('CREATE', 'UPDATE') THEN
        IF p_email IS NOT NULL THEN
            SELECT count(*) INTO n FROM utilizador
            WHERE lower(email) = lower(p_email) AND id IS DISTINCT FROM p_id;
            IF n > 0 THEN
                RAISE EXCEPTION 'Já existe um utilizador com o email %', p_email
                    USING ERRCODE = 'unique_violation';
            END IF;
        END IF;

        IF p_aprovado_por IS NOT NULL THEN
            SELECT count(*) INTO n
            FROM utilizador u
            JOIN cargo c ON c.id = u.cargo_id
            WHERE u.id = p_aprovado_por AND c.designacao = 'Administrador' AND u.ativo;
            IF n = 0 THEN
                RAISE EXCEPTION 'A conta só pode ser aprovada por um administrador ativo';
            END IF;
        END IF;
    END IF;

    IF v_operacao = 'CREATE' THEN
        IF p_cargo_id IS NULL OR p_nome IS NULL OR p_email IS NULL OR p_password_hash IS NULL THEN
            RAISE EXCEPTION 'Tem de indicar o cargo, o nome, o email e a password';
        END IF;

        -- contas aprovadas na criação ficam logo ativas; as restantes ficam pendentes
        INSERT INTO utilizador(cargo_id, cliente_id, nome, email, password_hash,
                               password_temporaria, aprovado_por, data_aprovacao)
        VALUES (p_cargo_id, p_cliente_id, p_nome, p_email, p_password_hash,
                COALESCE(p_password_temporaria, FALSE), p_aprovado_por,
                CASE WHEN p_aprovado_por IS NOT NULL THEN now() END)
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE utilizador
        SET cargo_id            = COALESCE(p_cargo_id, cargo_id),
            cliente_id          = COALESCE(p_cliente_id, cliente_id),
            nome                = COALESCE(p_nome, nome),
            email               = COALESCE(p_email, email),
            password_hash       = COALESCE(p_password_hash, password_hash),
            password_temporaria = COALESCE(p_password_temporaria, password_temporaria),
            ativo               = COALESCE(p_ativo, ativo),
            ausente             = COALESCE(p_ausente, ausente),
            aprovado_por        = COALESCE(p_aprovado_por, aprovado_por),
            data_aprovacao      = CASE WHEN p_aprovado_por IS NOT NULL THEN now()
                                       ELSE data_aprovacao END
        WHERE id = p_id;
        v_id := p_id;

    ELSIF v_operacao = 'DELETE' THEN
        UPDATE utilizador SET ativo = FALSE WHERE id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    -- Administrador e Colaborador são internos; só o cargo Cliente tem cliente associado.
    -- Se a regra falhar, a exceção desfaz a operação.
    IF v_operacao IN ('CREATE', 'UPDATE') THEN
        SELECT c.designacao, u.cliente_id INTO v_cargo, v_cliente
        FROM utilizador u
        JOIN cargo c ON c.id = u.cargo_id
        WHERE u.id = v_id;

        IF v_cargo = 'Cliente' AND v_cliente IS NULL THEN
            RAISE EXCEPTION 'Um utilizador com o cargo Cliente tem de ter um cliente associado';
        ELSIF v_cargo <> 'Cliente' AND v_cliente IS NOT NULL THEN
            RAISE EXCEPTION 'Só os utilizadores com o cargo Cliente podem ter cliente associado';
        END IF;

        IF v_cargo = 'Cliente' AND p_ausente THEN
            RAISE EXCEPTION 'Só as pessoas do laboratório podem ficar ausentes';
        END IF;
    END IF;

    RETURN v_id;
END;
$BODY$;

-- 2. Registo de Atividades: descrição do ausente e coluna tipo_acao
CREATE OR REPLACE VIEW vw_registo_auditoria AS
SELECT a.id, a.data_hora, a.utilizador_id,
       u.nome       AS autor,
       c.designacao AS cargo_autor,
       a.acao, a.entidade_afetada, a.id_entidade_afetada,
       CASE
           -- ordens: criada, e cada mudança de estado
           WHEN a.entidade_afetada = 'ordem_trabalho' AND a.acao = 'INSERT'
               THEN format('Criou a ordem n.º %s', a.id_entidade_afetada)
           WHEN a.entidade_afetada = 'ordem_trabalho' AND a.acao = 'UPDATE'
                AND ea.id IS DISTINCT FROM ep.id
               THEN format('A ordem n.º %s passou de "%s" para "%s"', a.id_entidade_afetada, ea.designacao, ep.designacao)

           -- etapas de produção: concluída, começada, atribuída
           WHEN a.entidade_afetada = 'etapa_trabalho' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'data_conclusao' IS NULL
                AND a.valores_posteriores ->> 'data_conclusao' IS NOT NULL
               THEN format('Concluiu a etapa "%s" do trabalho n.º %s',
                           a.valores_posteriores ->> 'nome', a.valores_posteriores ->> 'trabalho_id')
           WHEN a.entidade_afetada = 'etapa_trabalho' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'data_inicio' IS NULL
                AND a.valores_posteriores ->> 'data_inicio' IS NOT NULL
               THEN format('Começou a etapa "%s" do trabalho n.º %s',
                           a.valores_posteriores ->> 'nome', a.valores_posteriores ->> 'trabalho_id')
           WHEN a.entidade_afetada = 'etapa_trabalho' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'responsavel_id' IS DISTINCT FROM a.valores_posteriores ->> 'responsavel_id'
               THEN format('Atribuiu a etapa "%s" do trabalho n.º %s a %s',
                           a.valores_posteriores ->> 'nome', a.valores_posteriores ->> 'trabalho_id', ur.nome)

           -- contas
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'INSERT'
               THEN format('Criou a conta de %s', a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'UPDATE'
                AND a.valores_posteriores ? 'password_alterada'
               THEN format('Mudou a palavra-passe de %s', a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'data_aprovacao' IS NULL
                AND a.valores_posteriores ->> 'data_aprovacao' IS NOT NULL
               THEN format('Aprovou a conta de %s', a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'ativo' <> a.valores_posteriores ->> 'ativo'
               THEN format('%s a conta de %s',
                           CASE WHEN (a.valores_posteriores ->> 'ativo')::boolean THEN 'Reativou' ELSE 'Desativou' END,
                           a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'ausente' <> a.valores_posteriores ->> 'ausente'
               THEN format('Marcou %s como %s', a.valores_posteriores ->> 'nome',
                           CASE WHEN (a.valores_posteriores ->> 'ausente')::boolean THEN 'ausente' ELSE 'disponível' END)

           -- clínicas
           WHEN a.entidade_afetada = 'cliente' AND a.acao = 'INSERT'
               THEN format('Criou a clínica %s', a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'cliente' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'ativo' <> a.valores_posteriores ->> 'ativo'
               THEN format('%s a clínica %s',
                           CASE WHEN (a.valores_posteriores ->> 'ativo')::boolean THEN 'Reativou' ELSE 'Suspendeu' END,
                           a.valores_posteriores ->> 'nome')

           -- ficheiros
           WHEN a.entidade_afetada = 'ficheiro' AND a.acao = 'INSERT'
               THEN format('Enviou o ficheiro "%s"', a.valores_posteriores ->> 'nome')

           -- as outras alterações: descrição geral
           ELSE format('%s %s n.º %s',
                       CASE a.acao WHEN 'INSERT' THEN 'Criou' WHEN 'UPDATE' THEN 'Alterou' ELSE 'Apagou' END,
                       CASE a.entidade_afetada
                           WHEN 'ordem_trabalho'    THEN 'a ordem'
                           WHEN 'trabalho'          THEN 'o trabalho'
                           WHEN 'etapa_trabalho'    THEN 'a etapa'
                           WHEN 'cliente'           THEN 'a clínica'
                           WHEN 'utilizador'        THEN 'a conta'
                           WHEN 'cargo'             THEN 'o cargo'
                           WHEN 'tipo_trabalho'     THEN 'o tipo de trabalho'
                           WHEN 'estado_ordem'      THEN 'o estado'
                           WHEN 'alteracao_cliente' THEN 'o pedido de alteração'
                           WHEN 'ficheiro'          THEN 'o ficheiro'
                           ELSE a.entidade_afetada
                       END,
                       a.id_entidade_afetada)
       END AS descricao,
       a.valores_anteriores, a.valores_posteriores,
       CASE
           WHEN a.entidade_afetada = 'ordem_trabalho' AND a.acao = 'UPDATE'
                AND ea.designacao IN ('Concluído', 'Entregue')
                AND ep.designacao NOT IN ('Concluído', 'Entregue', 'Rejeitado')
               THEN 'Reabertura'
           WHEN a.entidade_afetada = 'ordem_trabalho' AND a.acao = 'UPDATE'
                AND ea.id IS DISTINCT FROM ep.id
               THEN 'Estado'
           WHEN a.entidade_afetada = 'etapa_trabalho' AND a.acao = 'UPDATE'
                AND (a.valores_anteriores ->> 'data_inicio' IS DISTINCT FROM a.valores_posteriores ->> 'data_inicio'
                     OR a.valores_anteriores ->> 'data_conclusao' IS DISTINCT FROM a.valores_posteriores ->> 'data_conclusao')
               THEN 'Estado'
           WHEN a.acao = 'INSERT' THEN 'Criação'
           WHEN a.acao = 'DELETE' THEN 'Eliminação'
           ELSE 'Atualização'
       END AS tipo_acao
FROM registo_auditoria a
LEFT JOIN utilizador u    ON u.id = a.utilizador_id
LEFT JOIN cargo c         ON c.id = u.cargo_id
-- estados da ordem antes e depois (para "passou de ... para ...")
LEFT JOIN estado_ordem ea ON ea.id = (a.valores_anteriores ->> 'estado_ordem_id')::bigint
LEFT JOIN estado_ordem ep ON ep.id = (a.valores_posteriores ->> 'estado_ordem_id')::bigint
-- responsável de uma etapa (para "atribuiu ... a ...")
LEFT JOIN utilizador ur   ON ur.id = (a.valores_posteriores ->> 'responsavel_id')::bigint;

-- 3. Aviso de mensagem nova na ordem (trigger T9)
CREATE OR REPLACE FUNCTION public.fn_trg_comentario_notificar()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_cargo_autor character varying;
    v_cliente_id  bigint;
    v_cliente     character varying;
BEGIN
    SELECT c.designacao INTO v_cargo_autor
    FROM utilizador u
    JOIN cargo c ON c.id = u.cargo_id
    WHERE u.id = NEW.utilizador_id;

    SELECT o.cliente_id, cl.nome INTO v_cliente_id, v_cliente
    FROM ordem_trabalho o
    JOIN cliente cl ON cl.id = o.cliente_id
    WHERE o.id = NEW.ordem_trabalho_id;

    IF v_cargo_autor = 'Cliente' THEN
        INSERT INTO notificacao(utilizador_id, ordem_trabalho_id, mensagem)
        SELECT u.id, NEW.ordem_trabalho_id,
               format('Nova mensagem de %s na ordem n.º %s.', v_cliente, NEW.ordem_trabalho_id)
        FROM utilizador u
        JOIN cargo c ON c.id = u.cargo_id
        WHERE c.designacao = 'Administrador' AND u.ativo;
    ELSE
        INSERT INTO notificacao(utilizador_id, ordem_trabalho_id, mensagem)
        SELECT u.id, NEW.ordem_trabalho_id,
               format('Nova mensagem do laboratório na ordem n.º %s.', NEW.ordem_trabalho_id)
        FROM utilizador u
        WHERE u.cliente_id = v_cliente_id AND u.ativo;
    END IF;

    RETURN NULL;
END;
$BODY$;

DROP TRIGGER IF EXISTS trg_comentario_notificar ON comentario;

CREATE TRIGGER trg_comentario_notificar
    AFTER INSERT ON comentario
    FOR EACH ROW
    WHEN (NEW.ordem_trabalho_id IS NOT NULL)
    EXECUTE FUNCTION fn_trg_comentario_notificar();

COMMIT;
