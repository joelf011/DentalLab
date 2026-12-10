-- =====================================================================
-- Atualização 12 — a natureza (física ou digital) passa a ser da encomenda
--   * ordem_trabalho: coluna natureza (FISICO ou DIGITAL), obrigatória; a clínica escolhe-a ao criar.
--     As ordens que já existem ficam DIGITAL se todos os seus trabalhos forem DIGITAL; as outras, FISICO.
--   * tipo_trabalho e trabalho: deixam de ter natureza (o tipo só tem as etapas;
--     o trabalho mostra a natureza da sua ordem).
--   * vw_trabalho: a natureza vem da ordem. vw_ordem_trabalho: coluna natureza no fim, e os
--     trabalhos (JSON) já sem natureza. vw_tipo_trabalho: sem natureza.
--   * fn_ordem_trabalho_crud e fn_criar_encomenda: parâmetro p_natureza (obrigatório ao criar).
--     fn_tipo_trabalho_crud e fn_trabalho_crud: sem p_natureza.
--
-- Para quem já tem a BD criada com o script_completo.sql anterior (no PC ou no Supabase),
-- depois das atualizações anteriores. Uma BD nova, criada com o script_completo.sql atual, já tem tudo.
-- Correr uma só vez, inteiro (no pgAdmin: Query Tool → F5; no Supabase: SQL Editor → Run).
-- Depois, correr outra vez o permissoes/utilizador_api.sql.
-- =====================================================================

BEGIN;

-- 1. A natureza passa para a ordem (por agora FISICO em todas)
ALTER TABLE ordem_trabalho ADD COLUMN natureza VARCHAR(10) NOT NULL DEFAULT 'FISICO';

-- As ordens em que todos os trabalhos são DIGITAL ficam DIGITAL.
-- A auditoria não regista esta passagem (não é uma ação de ninguém).
ALTER TABLE ordem_trabalho DISABLE TRIGGER trg_ordem_trabalho_auditoria;
UPDATE ordem_trabalho o SET natureza = 'DIGITAL'
WHERE EXISTS (SELECT 1 FROM trabalho t
              WHERE t.ordem_trabalho_id = o.id AND t.eliminado_em IS NULL)
  AND NOT EXISTS (SELECT 1 FROM trabalho t
                  WHERE t.ordem_trabalho_id = o.id AND t.eliminado_em IS NULL
                    AND t.natureza <> 'DIGITAL');
ALTER TABLE ordem_trabalho ENABLE TRIGGER trg_ordem_trabalho_auditoria;

-- daqui para a frente não há valor por omissão: a natureza indica-se ao criar
ALTER TABLE ordem_trabalho
    ALTER COLUMN natureza DROP DEFAULT,
    ADD CONSTRAINT ck_ordem_natureza CHECK (natureza IN ('FISICO', 'DIGITAL'));

-- 2. Vistas: o trabalho mostra a natureza da ordem; a ordem mostra a sua

-- Mostra os dentes (trabalho_dente) e a etapa atual (vista vw_trabalho_etapa_atual
-- do modelo físico). Não mostra trabalhos eliminados.
-- A natureza (física ou digital) é a da ordem: todos os trabalhos de uma ordem têm a mesma.
CREATE OR REPLACE VIEW vw_trabalho AS
SELECT t.id, t.ordem_trabalho_id,
       tt.nome AS tipo_trabalho,
       o.natureza, t.cor,
       ARRAY(SELECT d.numero_fdi FROM trabalho_dente d
             WHERE d.trabalho_id = t.id ORDER BY d.numero_fdi) AS dentes,
       ea.nome AS etapa_atual
FROM trabalho t
JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id
JOIN tipo_trabalho tt ON tt.id = t.tipo_trabalho_id
LEFT JOIN vw_trabalho_etapa_atual ea ON ea.trabalho_id = t.id
WHERE t.eliminado_em IS NULL;

-- Não mostra as ordens eliminadas.
-- No fim (acrescentadas depois), o que o site e a app mostram e assim não têm de calcular:
--   referencia       o número da ordem que se mostra: LCD-<ano>-<número com 4 algarismos>
--   estado_cliente   o estado resumido que a clínica vê: Iniciar, Processamento, Concluído (ou Rejeitado)
--   dias_para_prazo  dias que faltam até ao prazo de entrega (negativo: atrasada), pelo dia de Portugal
--   situacao_prazo   Atrasado, Urgente (até 2 dias), Próximo (até 7 dias) ou No prazo;
--                    NULL quando ainda não tem prazo ou já acabou
--   trabalhos        os trabalhos da ordem, em JSON, sem a etapa de produção (é interna do laboratório)
--   natureza         a encomenda é FISICO ou DIGITAL
CREATE OR REPLACE VIEW vw_ordem_trabalho AS
SELECT o.id,
       c.nome  AS cliente,
       uc.nome AS criado_por,
       ua.nome AS aceite_por,
       e.designacao AS estado,
       o.nome_medico_responsavel, o.nome_paciente, o.sexo_paciente, o.idade_paciente,
       o.data_proxima_consulta, o.observacoes, o.prazo_entrega,
       o.data_criacao, o.data_aceitacao, o.data_inicio, o.data_conclusao, o.data_entrega,
       o.motivo_espera, o.motivo_rejeicao,
       -- ids no fim (acrescentados depois): a API filtra as ordens de cada clínica e pelo estado
       o.cliente_id, o.estado_ordem_id,
       format('LCD-%s-%s', extract(year FROM o.data_criacao AT TIME ZONE 'Europe/Lisbon'),
              lpad(o.id::text, 4, '0')) AS referencia,
       CASE
           WHEN e.designacao IN ('Em avaliação', 'Por iniciar')                  THEN 'Iniciar'
           WHEN e.designacao IN ('Em processamento', 'Em espera', 'Em prova') THEN 'Processamento'
           WHEN e.designacao IN ('Concluído', 'Entregue')                     THEN 'Concluído'
           ELSE e.designacao
       END AS estado_cliente,
       o.prazo_entrega - h.hoje AS dias_para_prazo,
       CASE
           WHEN o.prazo_entrega IS NULL
                OR e.designacao IN ('Concluído', 'Entregue', 'Rejeitado') THEN NULL
           WHEN o.prazo_entrega < h.hoje      THEN 'Atrasado'
           WHEN o.prazo_entrega - h.hoje <= 2 THEN 'Urgente'
           WHEN o.prazo_entrega - h.hoje <= 7 THEN 'Próximo'
           ELSE 'No prazo'
       END AS situacao_prazo,
       (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                   'id', t.id, 'tipo_trabalho', t.tipo_trabalho,
                   'cor', t.cor, 'dentes', t.dentes) ORDER BY t.id), '[]'::jsonb)
        FROM vw_trabalho t
        WHERE t.ordem_trabalho_id = o.id) AS trabalhos,
       o.natureza
FROM ordem_trabalho o
JOIN cliente c          ON c.id = o.cliente_id
JOIN utilizador uc      ON uc.id = o.criado_por
LEFT JOIN utilizador ua ON ua.id = o.aceite_por
JOIN estado_ordem e     ON e.id = o.estado_ordem_id
-- o dia de hoje em Portugal (a BD pode estar noutro fuso horário, como no Supabase)
CROSS JOIN (SELECT (now() AT TIME ZONE 'Europe/Lisbon')::date AS hoje) h
WHERE o.eliminado_em IS NULL;

-- o tipo deixa de ter natureza: a vista é criada de novo (o CREATE OR REPLACE não tira colunas)
DROP VIEW vw_tipo_trabalho;
CREATE VIEW vw_tipo_trabalho AS
SELECT t.id, t.nome, t.descricao, t.ativo
FROM tipo_trabalho t;

-- 3. Funções (as assinaturas mudam: o DROP FUNCTION tira a versão antiga)

-- Sem estado indicado, a ordem é criada "Em avaliação".
-- Ao criar, a natureza (FISICO ou DIGITAL) é obrigatória: é da encomenda, vale para todos os trabalhos.
-- Ao indicar p_aceite_por, a data de aceitação é preenchida automaticamente.
-- DELETE é lógico: preenche eliminado_em.
DROP FUNCTION IF EXISTS public.fn_ordem_trabalho_crud(character varying, bigint, bigint, bigint, bigint, bigint,
    character varying, character varying, character, smallint, date, text, date,
    timestamptz, timestamptz, timestamptz, text, text);
CREATE OR REPLACE FUNCTION public.fn_ordem_trabalho_crud(
    p_operacao                character varying,
    p_id                      bigint,
    p_cliente_id              bigint            DEFAULT NULL,
    p_criado_por              bigint            DEFAULT NULL,
    p_estado_ordem_id         bigint            DEFAULT NULL,
    p_aceite_por              bigint            DEFAULT NULL,
    p_nome_medico_responsavel character varying DEFAULT NULL,
    p_nome_paciente           character varying DEFAULT NULL,
    p_sexo_paciente           character         DEFAULT NULL,
    p_idade_paciente          smallint          DEFAULT NULL,
    p_data_proxima_consulta   date              DEFAULT NULL,
    p_observacoes             text              DEFAULT NULL,
    p_prazo_entrega           date              DEFAULT NULL,
    p_data_inicio             timestamptz       DEFAULT NULL,
    p_data_conclusao          timestamptz       DEFAULT NULL,
    p_data_entrega            timestamptz       DEFAULT NULL,
    p_motivo_espera           text              DEFAULT NULL,
    p_motivo_rejeicao         text              DEFAULT NULL,
    p_natureza                character varying DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    v_estado   bigint;
    v_motivo   text;
    n          integer;
BEGIN
    IF v_operacao IN ('UPDATE', 'DELETE') THEN
        SELECT count(*) INTO n FROM ordem_trabalho WHERE id = p_id AND eliminado_em IS NULL;
        IF n = 0 THEN
            RAISE EXCEPTION 'A ordem de trabalho % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
    END IF;

    IF v_operacao IN ('CREATE', 'UPDATE') AND p_aceite_por IS NOT NULL THEN
        SELECT count(*) INTO n FROM utilizador
        WHERE id = p_aceite_por AND ativo AND cliente_id IS NULL;
        IF n = 0 THEN
            RAISE EXCEPTION 'A ordem só pode ser aceite por um utilizador ativo do laboratório';
        END IF;
    END IF;

    IF v_operacao = 'CREATE' THEN
        IF p_cliente_id IS NULL OR p_criado_por IS NULL OR p_nome_medico_responsavel IS NULL THEN
            RAISE EXCEPTION 'Tem de indicar o cliente, quem cria a ordem e o médico responsável';
        END IF;

        IF p_natureza IS NULL THEN
            RAISE EXCEPTION 'Tem de indicar a natureza da encomenda (FISICO ou DIGITAL)';
        END IF;

        SELECT count(*) INTO n FROM cliente WHERE id = p_cliente_id AND ativo;
        IF n = 0 THEN
            RAISE EXCEPTION 'O cliente % não existe ou está inativo', p_cliente_id;
        END IF;

        SELECT count(*) INTO n FROM utilizador WHERE id = p_criado_por AND ativo;
        IF n = 0 THEN
            RAISE EXCEPTION 'O utilizador % não existe ou está inativo', p_criado_por;
        END IF;

        IF p_estado_ordem_id IS NULL THEN
            SELECT id INTO v_estado FROM estado_ordem WHERE designacao = 'Em avaliação';
        ELSE
            v_estado := p_estado_ordem_id;
        END IF;

        INSERT INTO ordem_trabalho(cliente_id, criado_por, aceite_por, estado_ordem_id,
                                   nome_medico_responsavel, nome_paciente, sexo_paciente,
                                   idade_paciente, data_proxima_consulta, observacoes,
                                   prazo_entrega, data_aceitacao, data_inicio, data_conclusao,
                                   data_entrega, motivo_espera, motivo_rejeicao, natureza)
        VALUES (p_cliente_id, p_criado_por, p_aceite_por, v_estado,
                p_nome_medico_responsavel, p_nome_paciente, p_sexo_paciente,
                p_idade_paciente, p_data_proxima_consulta, p_observacoes,
                p_prazo_entrega, CASE WHEN p_aceite_por IS NOT NULL THEN now() END,
                p_data_inicio, p_data_conclusao, p_data_entrega, p_motivo_espera,
                p_motivo_rejeicao, upper(p_natureza))
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE ordem_trabalho
        SET estado_ordem_id         = COALESCE(p_estado_ordem_id, estado_ordem_id),
            aceite_por              = COALESCE(p_aceite_por, aceite_por),
            data_aceitacao          = CASE WHEN p_aceite_por IS NOT NULL
                                           THEN COALESCE(data_aceitacao, now())
                                           ELSE data_aceitacao END,
            nome_medico_responsavel = COALESCE(p_nome_medico_responsavel, nome_medico_responsavel),
            nome_paciente           = COALESCE(p_nome_paciente, nome_paciente),
            sexo_paciente           = COALESCE(p_sexo_paciente, sexo_paciente),
            idade_paciente          = COALESCE(p_idade_paciente, idade_paciente),
            data_proxima_consulta   = COALESCE(p_data_proxima_consulta, data_proxima_consulta),
            observacoes             = COALESCE(p_observacoes, observacoes),
            prazo_entrega           = COALESCE(p_prazo_entrega, prazo_entrega),
            data_inicio             = COALESCE(p_data_inicio, data_inicio),
            data_conclusao          = COALESCE(p_data_conclusao, data_conclusao),
            data_entrega            = COALESCE(p_data_entrega, data_entrega),
            motivo_espera           = COALESCE(p_motivo_espera, motivo_espera),
            motivo_rejeicao         = COALESCE(p_motivo_rejeicao, motivo_rejeicao),
            natureza                = COALESCE(upper(p_natureza), natureza)
        WHERE id = p_id;
        v_id := p_id;

    ELSIF v_operacao = 'DELETE' THEN
        UPDATE ordem_trabalho SET eliminado_em = now() WHERE id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    -- regra do modelo físico: no estado "Em espera" o motivo é obrigatório.
    -- Se falhar, a exceção desfaz a operação.
    IF v_operacao IN ('CREATE', 'UPDATE') THEN
        SELECT count(*) INTO n
        FROM ordem_trabalho o
        JOIN estado_ordem e ON e.id = o.estado_ordem_id
        WHERE o.id = v_id AND e.designacao = 'Em espera' AND o.motivo_espera IS NULL;
        IF n > 0 THEN
            RAISE EXCEPTION 'O motivo de espera é obrigatório no estado "Em espera"';
        END IF;
    END IF;

    RETURN v_id;
END;
$BODY$;

-- CREATE, UPDATE e DELETE; devolve o id do registo afetado.
-- Em UPDATE, os parâmetros a NULL mantêm o valor atual.
-- DELETE desativa o tipo (ativo = FALSE); UPDATE com p_ativo = TRUE reativa-o.
DROP FUNCTION IF EXISTS public.fn_tipo_trabalho_crud(character varying, bigint, character varying, text, boolean, character varying);
CREATE OR REPLACE FUNCTION public.fn_tipo_trabalho_crud(
    p_operacao  character varying,
    p_id        bigint,
    p_nome      character varying DEFAULT NULL,
    p_descricao text              DEFAULT NULL,
    p_ativo     boolean           DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    n          integer;
BEGIN
    IF v_operacao IN ('UPDATE', 'DELETE') THEN
        SELECT count(*) INTO n FROM tipo_trabalho WHERE id = p_id;
        IF n = 0 THEN
            RAISE EXCEPTION 'O tipo de trabalho % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
    END IF;

    IF v_operacao IN ('CREATE', 'UPDATE') AND p_nome IS NOT NULL THEN
        SELECT count(*) INTO n FROM tipo_trabalho
        WHERE nome = p_nome AND id IS DISTINCT FROM p_id;
        IF n > 0 THEN
            RAISE EXCEPTION 'Já existe o tipo de trabalho %', p_nome
                USING ERRCODE = 'unique_violation';
        END IF;
    END IF;

    IF v_operacao = 'CREATE' THEN
        IF p_nome IS NULL OR trim(p_nome) = '' THEN
            RAISE EXCEPTION 'Tem de indicar o nome do tipo de trabalho';
        END IF;

        INSERT INTO tipo_trabalho(nome, descricao)
        VALUES (p_nome, p_descricao)
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE tipo_trabalho
        SET nome      = COALESCE(p_nome, nome),
            descricao = COALESCE(p_descricao, descricao),
            ativo     = COALESCE(p_ativo, ativo)
        WHERE id = p_id;
        v_id := p_id;

    ELSIF v_operacao = 'DELETE' THEN
        UPDATE tipo_trabalho SET ativo = FALSE WHERE id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    RETURN v_id;
END;
$BODY$;

-- p_dentes é a lista de dentes (números FDI); em UPDATE substitui a lista anterior.
-- No CREATE são copiadas as etapas configuradas para o tipo de trabalho.
-- A natureza não é do trabalho: é da sua ordem (fn_ordem_trabalho_crud).
-- DELETE é lógico: preenche eliminado_em.
DROP FUNCTION IF EXISTS public.fn_trabalho_crud(character varying, bigint, bigint, bigint, character varying, character varying, smallint[]);
CREATE OR REPLACE FUNCTION public.fn_trabalho_crud(
    p_operacao          character varying,
    p_id                bigint,
    p_ordem_trabalho_id bigint            DEFAULT NULL,
    p_tipo_trabalho_id  bigint            DEFAULT NULL,
    p_cor               character varying DEFAULT NULL,
    p_dentes            smallint[]        DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    n          integer;
    i          integer;
BEGIN
    IF v_operacao IN ('UPDATE', 'DELETE') THEN
        SELECT count(*) INTO n FROM trabalho WHERE id = p_id AND eliminado_em IS NULL;
        IF n = 0 THEN
            RAISE EXCEPTION 'O trabalho % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
    END IF;

    IF v_operacao = 'CREATE' THEN
        IF p_ordem_trabalho_id IS NULL OR p_tipo_trabalho_id IS NULL THEN
            RAISE EXCEPTION 'Tem de indicar a ordem e o tipo de trabalho';
        END IF;

        IF p_dentes IS NULL OR array_length(p_dentes, 1) IS NULL THEN
            RAISE EXCEPTION 'Tem de indicar pelo menos um dente';
        END IF;

        SELECT count(*) INTO n FROM ordem_trabalho
        WHERE id = p_ordem_trabalho_id AND eliminado_em IS NULL;
        IF n = 0 THEN
            RAISE EXCEPTION 'A ordem de trabalho % não existe', p_ordem_trabalho_id
                USING ERRCODE = 'no_data_found';
        END IF;

        SELECT count(*) INTO n FROM tipo_trabalho WHERE id = p_tipo_trabalho_id AND ativo;
        IF n = 0 THEN
            RAISE EXCEPTION 'O tipo de trabalho % não existe ou está inativo', p_tipo_trabalho_id;
        END IF;

        INSERT INTO trabalho(ordem_trabalho_id, tipo_trabalho_id, cor)
        VALUES (p_ordem_trabalho_id, p_tipo_trabalho_id, p_cor)
        RETURNING id INTO v_id;

        -- cópia das etapas do tipo de trabalho (regra do modelo físico)
        INSERT INTO etapa_trabalho(trabalho_id, etapa_id, nome, ordem)
        SELECT v_id, e.id, e.nome, ett.ordem
        FROM etapa_tipo_trabalho ett
        JOIN etapa e ON e.id = ett.etapa_id
        WHERE ett.tipo_trabalho_id = p_tipo_trabalho_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE trabalho
        SET cor = COALESCE(p_cor, cor)
        WHERE id = p_id;
        v_id := p_id;

        IF p_dentes IS NOT NULL THEN
            IF array_length(p_dentes, 1) IS NULL THEN
                RAISE EXCEPTION 'Tem de indicar pelo menos um dente';
            END IF;
            DELETE FROM trabalho_dente WHERE trabalho_id = v_id;
        END IF;

    ELSIF v_operacao = 'DELETE' THEN
        UPDATE trabalho SET eliminado_em = now() WHERE id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    -- gravação dos dentes, ignorando números repetidos
    IF v_operacao IN ('CREATE', 'UPDATE') AND p_dentes IS NOT NULL THEN
        FOR i IN 1..array_length(p_dentes, 1) LOOP
            SELECT count(*) INTO n FROM trabalho_dente
            WHERE trabalho_id = v_id AND numero_fdi = p_dentes[i];
            IF n = 0 THEN
                INSERT INTO trabalho_dente(trabalho_id, numero_fdi) VALUES (v_id, p_dentes[i]);
            END IF;
        END LOOP;
    END IF;

    RETURN v_id;
END;
$BODY$;

-- O cliente e o autor são determinados pela API a partir da sessão.
-- A natureza (FISICO ou DIGITAL) é obrigatória e é da encomenda: vale para todos os trabalhos.
-- Os erros dos CRUD propagam-se ao chamador e anulam toda a encomenda.
DROP FUNCTION IF EXISTS public.fn_criar_encomenda(bigint, bigint, character varying, character varying,
    character, smallint, date, text, jsonb);
CREATE OR REPLACE FUNCTION public.fn_criar_encomenda(
    p_cliente_id              bigint,
    p_criado_por              bigint,
    p_nome_medico_responsavel character varying,
    p_nome_paciente           character varying DEFAULT NULL,
    p_sexo_paciente           character         DEFAULT NULL,
    p_idade_paciente          smallint          DEFAULT NULL,
    p_data_proxima_consulta   date              DEFAULT NULL,
    p_observacoes             text              DEFAULT NULL,
    p_trabalhos               jsonb             DEFAULT NULL,
    p_natureza                character varying DEFAULT NULL)
RETURNS bigint
LANGUAGE plpgsql
AS $BODY$
DECLARE
    v_ordem bigint;
    v_trabalho record;
BEGIN
    IF jsonb_typeof(p_trabalhos) IS DISTINCT FROM 'array' OR p_trabalhos = '[]'::jsonb THEN
        RAISE EXCEPTION 'Tem de indicar pelo menos um trabalho';
    END IF;

    v_ordem := fn_ordem_trabalho_crud('CREATE', NULL,
        p_cliente_id              => p_cliente_id,
        p_criado_por              => p_criado_por,
        p_nome_medico_responsavel => p_nome_medico_responsavel,
        p_nome_paciente           => p_nome_paciente,
        p_sexo_paciente           => p_sexo_paciente,
        p_idade_paciente          => p_idade_paciente,
        p_data_proxima_consulta   => p_data_proxima_consulta,
        p_observacoes             => p_observacoes,
        p_natureza                => p_natureza);

    FOR v_trabalho IN
        SELECT * FROM jsonb_to_recordset(p_trabalhos) AS t(
            tipo_trabalho_id bigint, cor varchar, dentes smallint[])
    LOOP
        PERFORM fn_trabalho_crud('CREATE', NULL,
            p_ordem_trabalho_id => v_ordem,
            p_tipo_trabalho_id  => v_trabalho.tipo_trabalho_id,
            p_cor               => v_trabalho.cor,
            p_dentes            => v_trabalho.dentes);
    END LOOP;

    RETURN v_ordem;
END;
$BODY$;

-- 4. O tipo e o trabalho deixam de ter natureza (as restrições ck_*_natureza saem com a coluna)
ALTER TABLE trabalho DROP COLUMN natureza;
ALTER TABLE tipo_trabalho DROP COLUMN natureza;

COMMIT;
