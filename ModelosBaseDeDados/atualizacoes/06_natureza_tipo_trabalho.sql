-- Atualização 06 — natureza no tipo de trabalho.
-- Correr na BD existente. Os tipos existentes ficam FISICO.
-- As definições da vista e das funções correspondem ao SQL de instalação.

BEGIN;

ALTER TABLE tipo_trabalho
    ADD COLUMN natureza VARCHAR(10) NOT NULL DEFAULT 'FISICO',
    ADD CONSTRAINT ck_tipo_trabalho_natureza CHECK (natureza IN ('FISICO', 'DIGITAL'));

CREATE OR REPLACE VIEW vw_tipo_trabalho AS
SELECT t.id, t.nome, t.descricao, t.ativo, t.natureza
FROM tipo_trabalho t;

DROP FUNCTION IF EXISTS public.fn_tipo_trabalho_crud(character varying, bigint, character varying, text, boolean);
CREATE OR REPLACE FUNCTION public.fn_tipo_trabalho_crud(
    p_operacao  character varying,
    p_id        bigint,
    p_nome      character varying DEFAULT NULL,
    p_descricao text              DEFAULT NULL,
    p_ativo     boolean           DEFAULT NULL,
    p_natureza  character varying DEFAULT NULL)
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

        INSERT INTO tipo_trabalho(nome, descricao, natureza)
        VALUES (p_nome, p_descricao, COALESCE(upper(p_natureza), 'FISICO'))
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE tipo_trabalho
        SET nome      = COALESCE(p_nome, nome),
            descricao = COALESCE(p_descricao, descricao),
            ativo     = COALESCE(p_ativo, ativo),
            natureza  = COALESCE(upper(p_natureza), natureza)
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

CREATE OR REPLACE FUNCTION public.fn_trabalho_crud(
    p_operacao          character varying,
    p_id                bigint,
    p_ordem_trabalho_id bigint            DEFAULT NULL,
    p_tipo_trabalho_id  bigint            DEFAULT NULL,
    p_natureza          character varying DEFAULT NULL,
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
    v_natureza_tipo tipo_trabalho.natureza%TYPE;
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

        SELECT natureza INTO v_natureza_tipo
        FROM tipo_trabalho WHERE id = p_tipo_trabalho_id AND ativo;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'O tipo de trabalho % não existe ou está inativo', p_tipo_trabalho_id;
        END IF;

        INSERT INTO trabalho(ordem_trabalho_id, tipo_trabalho_id, natureza, cor)
        VALUES (p_ordem_trabalho_id, p_tipo_trabalho_id, COALESCE(upper(p_natureza), v_natureza_tipo), p_cor)
        RETURNING id INTO v_id;

        -- cópia das etapas do tipo de trabalho (regra do modelo físico)
        INSERT INTO etapa_trabalho(trabalho_id, etapa_id, nome, ordem)
        SELECT v_id, e.id, e.nome, ett.ordem
        FROM etapa_tipo_trabalho ett
        JOIN etapa e ON e.id = ett.etapa_id
        WHERE ett.tipo_trabalho_id = p_tipo_trabalho_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE trabalho
        SET natureza = COALESCE(upper(p_natureza), natureza),
            cor      = COALESCE(p_cor, cor)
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

COMMIT;
