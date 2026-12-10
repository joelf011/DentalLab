-- =====================================================================
-- Atualização 13 — a data da próxima consulta é obrigatória na encomenda nova
--   * fn_criar_encomenda: sem a data da próxima consulta, ou com uma data que já passou
--     (conta o dia de Portugal), dá erro "Tem de indicar a data da próxima consulta,
--     de hoje em diante" (a API responde 400). As encomendas que já existem não mudam.
--
-- Para quem já tem a BD criada com o script_completo.sql anterior (no PC ou no Supabase),
-- depois das atualizações anteriores (a 12 tem de vir antes). Uma BD nova, criada com o
-- script_completo.sql atual, já tem tudo.
-- Correr uma só vez, inteiro (no pgAdmin: Query Tool → F5; no Supabase: SQL Editor → Run).
-- Depois, correr outra vez o permissoes/utilizador_api.sql.
-- =====================================================================

BEGIN;

-- O cliente e o autor são determinados pela API a partir da sessão.
-- A natureza (FISICO ou DIGITAL) é obrigatória e é da encomenda: vale para todos os trabalhos.
-- A data da próxima consulta é obrigatória e não pode já ter passado (conta o dia de Portugal).
-- Os erros dos CRUD propagam-se ao chamador e anulam toda a encomenda.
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

    -- o dia de hoje em Portugal (a BD pode estar noutro fuso horário, como no Supabase)
    IF p_data_proxima_consulta IS NULL
       OR p_data_proxima_consulta < (now() AT TIME ZONE 'Europe/Lisbon')::date THEN
        RAISE EXCEPTION 'Tem de indicar a data da próxima consulta, de hoje em diante';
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

COMMIT;
