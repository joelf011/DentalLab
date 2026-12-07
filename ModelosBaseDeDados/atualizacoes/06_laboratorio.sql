-- Atualização 06 — configuração do laboratório.
-- Correr na BD existente. Usa a função de auditoria já instalada.

BEGIN;

CREATE TABLE laboratorio (
    id           SMALLINT     PRIMARY KEY DEFAULT 1,
    nome         VARCHAR(150) NOT NULL,
    nif          VARCHAR(9),
    morada       VARCHAR(255),
    telefone     VARCHAR(20),
    email        VARCHAR(254),
    apresentacao TEXT,
    CONSTRAINT ck_laboratorio_id CHECK (id = 1),
    CONSTRAINT ck_laboratorio_nif CHECK (nif ~ '^[0-9]{9}$'),
    CONSTRAINT ck_laboratorio_email CHECK (email ~ '^[^[:space:]@]+@[^[:space:]@.]+(\.[^[:space:]@.]+)+$')
);

CREATE OR REPLACE VIEW vw_laboratorio AS
SELECT id, nome, nif, morada, telefone, email, apresentacao
FROM laboratorio;

-- Os parâmetros a NULL deixam os campos atuais por alterar.
CREATE OR REPLACE FUNCTION public.fn_atualizar_laboratorio(
    p_nome         character varying DEFAULT NULL,
    p_nif          character varying DEFAULT NULL,
    p_morada       character varying DEFAULT NULL,
    p_telefone     character varying DEFAULT NULL,
    p_email        character varying DEFAULT NULL,
    p_apresentacao text              DEFAULT NULL)
RETURNS smallint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_id smallint;
BEGIN
    IF p_nif IS NOT NULL AND p_nif !~ '^[0-9]{9}$' THEN
        RAISE EXCEPTION 'O NIF do laboratório tem de ter 9 algarismos';
    END IF;

    IF p_email IS NOT NULL
       AND (length(p_email) > 254 OR p_email !~ '^[^[:space:]@]+@[^[:space:]@.]+(\.[^[:space:]@.]+)+$') THEN
        RAISE EXCEPTION 'Indique um email válido para o laboratório';
    END IF;

    UPDATE laboratorio
    SET nome         = COALESCE(p_nome, nome),
        nif          = COALESCE(p_nif, nif),
        morada       = COALESCE(p_morada, morada),
        telefone     = COALESCE(p_telefone, telefone),
        email        = COALESCE(p_email, email),
        apresentacao = COALESCE(p_apresentacao, apresentacao)
    WHERE id = 1
    RETURNING id INTO v_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Os dados do laboratório não existem'
            USING ERRCODE = 'no_data_found';
    END IF;

    RETURN v_id;
END;
$BODY$;

CREATE TRIGGER trg_laboratorio_auditoria
    AFTER INSERT OR UPDATE OR DELETE ON laboratorio
    FOR EACH ROW EXECUTE FUNCTION fn_trg_auditoria();

INSERT INTO laboratorio (nome) VALUES ('Laboratório Catarina Domingos');

COMMIT;
