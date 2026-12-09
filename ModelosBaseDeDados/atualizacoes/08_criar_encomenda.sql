-- Atualização 08 - criação de encomendas. Requer a atualização 06.
BEGIN;

-- O cliente e o autor são determinados pela API a partir da sessão.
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
    p_trabalhos               jsonb             DEFAULT NULL)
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
        p_observacoes             => p_observacoes);

    FOR v_trabalho IN
        SELECT * FROM jsonb_to_recordset(p_trabalhos) AS t(
            tipo_trabalho_id bigint, natureza varchar, cor varchar, dentes smallint[])
    LOOP
        PERFORM fn_trabalho_crud('CREATE', NULL,
            p_ordem_trabalho_id => v_ordem,
            p_tipo_trabalho_id  => v_trabalho.tipo_trabalho_id,
            p_natureza          => v_trabalho.natureza,
            p_cor               => v_trabalho.cor,
            p_dentes            => v_trabalho.dentes);
    END LOOP;

    RETURN v_ordem;
END;
$BODY$;

COMMIT;
