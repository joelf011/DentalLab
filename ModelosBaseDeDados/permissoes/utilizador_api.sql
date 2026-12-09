-- Utilizador da BD só para a API (api_dentallab), com o mínimo que a API precisa:
--   - ler as vistas vw_*;
--   - executar as funções fn_* e os procedimentos pr_*.
-- Não pode ler nem mudar as tabelas diretamente, nem criar, alterar ou apagar nada.
--
-- Como a API escreve só através das funções e dos procedimentos, estes passam a correr com as
-- permissões do dono da BD (SECURITY DEFINER), como uma "porta" controlada para as tabelas.
-- Cada um fica com o search_path fixo (public), para ninguém o enganar com tabelas falsas noutro esquema.
--
-- No Supabase também tira as permissões que os papéis do Supabase (anon, authenticated, service_role)
-- recebem por omissão no esquema public: a API não os usa, e assim ninguém chega aos dados por eles.
-- Numa BD sem esses papéis (ex.: no PC), essa parte é ignorada.
--
-- Quando se corre: no SQL Editor do Supabase (ou no Query Tool do pgAdmin, na BD abd_lab_cd),
-- com o utilizador dono da BD (postgres). Pode correr-se mais do que uma vez.
-- Correr OUTRA VEZ depois de cada ficheiro de atualizacoes/: o CREATE OR REPLACE de uma função
-- tira-lhe o SECURITY DEFINER e o search_path, e as vistas e funções novas precisam das permissões.
--
-- A palavra-passe NÃO fica neste ficheiro (vai para o Git). Ver os passos no ModelosBaseDeDados/README.md.

BEGIN;

-- 1. O utilizador (sem palavra-passe: define-se à parte)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'api_dentallab') THEN
        CREATE ROLE api_dentallab LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE;
    END IF;
END $$;

-- 2. Pode usar o esquema public, mas não criar nada nele
GRANT USAGE ON SCHEMA public TO api_dentallab;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE CREATE ON SCHEMA public FROM api_dentallab;

-- 3. Tabelas: nenhuma permissão para o api_dentallab (se alguma tivesse sido dada antes, sai)
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM api_dentallab;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM api_dentallab;

-- 4. Papéis do Supabase: sem nenhuma permissão nas tabelas, vistas, sequências e funções do public,
--    nem nas que se criarem depois (privilégios por omissão do dono, ALTER DEFAULT PRIVILEGES)
DO $$
DECLARE
    v_papel text;
BEGIN
    FOREACH v_papel IN ARRAY ARRAY['anon', 'authenticated', 'service_role']
    LOOP
        CONTINUE WHEN NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_papel);
        EXECUTE format('REVOKE ALL ON ALL TABLES IN SCHEMA public FROM %I', v_papel);
        EXECUTE format('REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM %I', v_papel);
        EXECUTE format('REVOKE ALL ON ALL ROUTINES IN SCHEMA public FROM %I', v_papel);
        EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM %I', v_papel);
        EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM %I', v_papel);
        EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON ROUTINES FROM %I', v_papel);
    END LOOP;
END $$;

-- 5. Vistas vw_*: só ler.
--    As vistas leem as tabelas com as permissões do dono da vista, por isso chega o SELECT na vista.
DO $$
DECLARE
    v_vista record;
BEGIN
    FOR v_vista IN
        SELECT viewname FROM pg_views WHERE schemaname = 'public' AND viewname LIKE 'vw\_%'
    LOOP
        EXECUTE format('GRANT SELECT ON public.%I TO api_dentallab', v_vista.viewname);
    END LOOP;
END $$;

-- 6. Funções fn_* e procedimentos pr_*
DO $$
DECLARE
    v_rotina record;
    v_tipo   text;
BEGIN
    FOR v_rotina IN
        SELECT p.oid::regprocedure AS assinatura,
               p.proname,
               p.prokind,
               p.prorettype = 'trigger'::regtype AS de_trigger
        FROM pg_proc p
        JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public'
          AND (p.proname LIKE 'fn\_%' OR p.proname LIKE 'pr\_%')
    LOOP
        v_tipo := CASE WHEN v_rotina.prokind = 'p' THEN 'PROCEDURE' ELSE 'FUNCTION' END;

        -- Por omissão, qualquer utilizador (PUBLIC) pode executar uma função: tira-se a todos
        EXECUTE format('REVOKE EXECUTE ON %s %s FROM PUBLIC', v_tipo, v_rotina.assinatura);

        -- As funções dos triggers (fn_trg_*) não se chamam: correm sozinhas quando uma tabela muda,
        -- com as permissões de quem fez a mudança (aqui, uma função SECURITY DEFINER). Ficam como estão.
        CONTINUE WHEN v_rotina.de_trigger;

        -- O pr_definir_utilizador diz à BD quem está a fazer a alteração (para a auditoria) e não
        -- mexe em tabelas. Fica como está: com um search_path fixo, o PostgreSQL desfazia esse valor
        -- quando o procedimento acaba, e a auditoria ficava sem utilizador.
        IF v_rotina.proname <> 'pr_definir_utilizador' THEN
            EXECUTE format('ALTER %s %s SECURITY DEFINER SET search_path = public, pg_temp',
                           v_tipo, v_rotina.assinatura);
        END IF;

        EXECUTE format('GRANT EXECUTE ON %s %s TO api_dentallab', v_tipo, v_rotina.assinatura);
    END LOOP;
END $$;

COMMIT;
