-- =====================================================================
-- Atualização 15 — anexos ligados à nota
--   * ficheiro.comentario_id (nova, no fim): a nota com que o ficheiro foi enviado
--     (NULL: ficheiro solto); vw_ficheiro ganha no fim comentario_id.
--   * fn_comentario_crud: parâmetro p_ficheiros (os ids dos anexos, enviados pela mesma pessoa
--     para a mesma ordem ou trabalho); em DELETE, os anexos da nota são eliminados com ela.
--   * fn_ficheiro_crud: o anexo de uma nota não se apaga sozinho (erro 55000; a API responde 409).
--
-- Para quem já tem a BD criada com o script_completo.sql anterior (no PC ou no Supabase),
-- depois das atualizações anteriores (até à 14). Uma BD nova, criada com o
-- script_completo.sql atual, já tem tudo.
-- As notas com anexos que já existem ficam sem a ligação (os ficheiros delas são tratados como soltos).
-- Correr uma só vez, inteiro (no pgAdmin: Query Tool → F5; no Supabase: SQL Editor → Run).
-- Depois, correr outra vez o permissoes/utilizador_api.sql.
-- =====================================================================

BEGIN;

-- ficheiro: a nota de que é anexo
ALTER TABLE ficheiro ADD COLUMN IF NOT EXISTS comentario_id BIGINT
    CONSTRAINT fk_ficheiro_comentario REFERENCES comentario (id);
CREATE INDEX IF NOT EXISTS ix_ficheiro_comentario ON ficheiro (comentario_id);

CREATE OR REPLACE VIEW vw_ficheiro AS
SELECT f.id, f.ordem_trabalho_id, f.trabalho_id,
       tf.designacao AS tipo,
       f.nome, f.localizacao,
       f.carregado_por AS carregado_por_id,
       u.nome AS carregado_por,
       f.data_carregamento,
       -- no fim (atualização 15): a nota de que o ficheiro é anexo (NULL: ficheiro solto)
       f.comentario_id
FROM ficheiro f
JOIN tipo_ficheiro tf ON tf.id = f.tipo_ficheiro_id
JOIN utilizador u     ON u.id = f.carregado_por
WHERE f.eliminado_em IS NULL;


-- Comentário de uma ordem (p_ordem_trabalho_id: a clínica vê-o) ou de um trabalho
-- (p_trabalho_id: nota interna do laboratório). Indica-se um dos dois, nunca os dois.
-- Em UPDATE só muda o conteúdo (o trigger preenche data_edicao). DELETE é lógico: preenche eliminado_em,
-- e os anexos da nota (ficheiro.comentario_id) são eliminados com ela.
-- p_etapa_trabalho_id (só com p_trabalho_id): nota de transição da etapa concluída (pr_concluir_etapa).
-- p_ficheiros (em CREATE): os ids dos anexos, já enviados pela mesma pessoa para a mesma ordem ou trabalho.
DROP FUNCTION IF EXISTS public.fn_comentario_crud(character varying, bigint, bigint, bigint, bigint, text);
DROP FUNCTION IF EXISTS public.fn_comentario_crud(character varying, bigint, bigint, bigint, bigint, text, bigint);

CREATE OR REPLACE FUNCTION public.fn_comentario_crud(
    p_operacao          character varying,
    p_id                bigint,
    p_ordem_trabalho_id bigint  DEFAULT NULL,
    p_trabalho_id       bigint  DEFAULT NULL,
    p_utilizador_id     bigint  DEFAULT NULL,
    p_conteudo          text    DEFAULT NULL,
    p_etapa_trabalho_id bigint  DEFAULT NULL,
    p_ficheiros         bigint[] DEFAULT NULL)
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

        -- os anexos: enviados por quem escreve, para a mesma ordem ou trabalho, e ainda de nenhuma nota
        IF cardinality(p_ficheiros) > 0 THEN
            SELECT count(*) INTO n FROM ficheiro
            WHERE id IN (SELECT DISTINCT unnest(p_ficheiros))
              AND eliminado_em IS NULL AND comentario_id IS NULL
              AND carregado_por = p_utilizador_id
              AND ordem_trabalho_id IS NOT DISTINCT FROM p_ordem_trabalho_id
              AND trabalho_id IS NOT DISTINCT FROM p_trabalho_id;
            IF n <> (SELECT count(DISTINCT f) FROM unnest(p_ficheiros) AS f) THEN
                RAISE EXCEPTION 'Os anexos têm de ser ficheiros enviados por quem escreve, para a mesma encomenda ou trabalho';
            END IF;
        END IF;

        -- ordem ou trabalho, nunca os dois (regra ck_comentario_associacao da tabela)
        INSERT INTO comentario(ordem_trabalho_id, trabalho_id, utilizador_id, conteudo, etapa_trabalho_id)
        VALUES (p_ordem_trabalho_id, p_trabalho_id, p_utilizador_id, p_conteudo, p_etapa_trabalho_id)
        RETURNING id INTO v_id;

        IF cardinality(p_ficheiros) > 0 THEN
            UPDATE ficheiro SET comentario_id = v_id WHERE id = ANY (p_ficheiros);
        END IF;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE comentario SET conteudo = COALESCE(p_conteudo, conteudo) WHERE id = p_id;
        v_id := p_id;

    ELSIF v_operacao = 'DELETE' THEN
        UPDATE comentario SET eliminado_em = now() WHERE id = p_id;
        -- os anexos da nota saem com ela
        UPDATE ficheiro SET eliminado_em = now() WHERE comentario_id = p_id AND eliminado_em IS NULL;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    RETURN v_id;
END;
$BODY$;


-- Ficheiro de uma ordem (a clínica vê-o) ou de um trabalho (interno do laboratório).
-- O ficheiro em si fica guardado pela API; aqui guarda-se o nome original e a localizacao.
-- Só tem CREATE e DELETE (lógico: preenche eliminado_em).
-- O anexo de uma nota não se apaga sozinho: apaga-se com a nota (fn_comentario_crud DELETE).
CREATE OR REPLACE FUNCTION public.fn_ficheiro_crud(
    p_operacao          character varying,
    p_id                bigint,
    p_tipo_ficheiro_id  bigint            DEFAULT NULL,
    p_ordem_trabalho_id bigint            DEFAULT NULL,
    p_trabalho_id       bigint            DEFAULT NULL,
    p_carregado_por     bigint            DEFAULT NULL,
    p_nome              character varying DEFAULT NULL,
    p_localizacao       text              DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    n          integer;
BEGIN
    IF v_operacao = 'CREATE' THEN
        IF p_tipo_ficheiro_id IS NULL OR p_carregado_por IS NULL
           OR p_nome IS NULL OR p_localizacao IS NULL THEN
            RAISE EXCEPTION 'Tem de indicar o tipo, quem carrega, o nome e a localização do ficheiro';
        END IF;

        SELECT count(*) INTO n FROM tipo_ficheiro WHERE id = p_tipo_ficheiro_id;
        IF n = 0 THEN
            RAISE EXCEPTION 'O tipo de ficheiro % não existe', p_tipo_ficheiro_id;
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

        -- ordem ou trabalho, nunca os dois (regra ck_ficheiro_associacao da tabela)
        INSERT INTO ficheiro(tipo_ficheiro_id, ordem_trabalho_id, trabalho_id, carregado_por, nome, localizacao)
        VALUES (p_tipo_ficheiro_id, p_ordem_trabalho_id, p_trabalho_id, p_carregado_por, p_nome, p_localizacao)
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'DELETE' THEN
        SELECT count(*) INTO n FROM ficheiro WHERE id = p_id AND eliminado_em IS NULL;
        IF n = 0 THEN
            RAISE EXCEPTION 'O ficheiro % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
        SELECT count(*) INTO n FROM ficheiro WHERE id = p_id AND comentario_id IS NOT NULL;
        IF n > 0 THEN
            RAISE EXCEPTION 'Este ficheiro é anexo de uma nota: apaga-se com a nota, na aba Notas'
                USING ERRCODE = 'object_not_in_prerequisite_state';
        END IF;
        UPDATE ficheiro SET eliminado_em = now() WHERE id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE ou DELETE)', p_operacao;
    END IF;

    RETURN v_id;
END;
$BODY$;

COMMIT;
