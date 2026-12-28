-- =====================================================================
-- ABD — Lab CD (DentalLab) — 07. Dados de exemplo (opcional)
--
-- Dados para experimentar a aplicação e ver os triggers a funcionar.
-- Não faz parte do script de criação: corre-se à parte, depois do script_completo.sql.
-- Pode correr-se mais do que uma vez (se os dados já existirem, não faz nada).
--
-- Tem duas partes:
--   1. o mínimo para experimentar (uma colaboradora, uma clínica e duas ordens);
--   2. a demonstração: mais clínicas e colaboradores e ordens em todos os estados,
--      para o painel, a produção e os prazos terem conteúdo.
-- Tudo é feito com as funções e os procedimentos da BD (e não com INSERT), para os
-- triggers, as notificações e a auditoria funcionarem como na aplicação.
--
-- Contas criadas (além do administrador do 06_dados_iniciais.sql):
--   ana@dentallab.local                colaboradora                  password: Admin#2026
--   bruno@dentallab.local              colaborador                   password: Admin#2026
--   carla@dentallab.local              colaboradora (ausente)        password: Admin#2026
--   clinica.teste@dentallab.local      clínica                       password: Clinica#2026
--   clinica.sorriso@dentallab.local    clínica                       password: Clinica#2026
--   consultorio.mendes@dentallab.local clínica (ainda por aprovar)   password: Clinica#2026
-- =====================================================================

DO $$
DECLARE
    v_admin     bigint;
    v_colab     bigint;
    v_cliente   bigint;
    v_clinica   bigint;   -- conta de acesso da clínica
    v_coroa     bigint;
    v_protese   bigint;
    v_ordem1    bigint;
    v_ordem2    bigint;
BEGIN
    IF EXISTS (SELECT 1 FROM utilizador WHERE email = 'ana@dentallab.local') THEN
        RAISE NOTICE 'Os dados de exemplo já existem. Nada a fazer.';
        RETURN;
    END IF;

    SELECT id INTO v_admin FROM utilizador WHERE email = 'admin@dentallab.local';
    -- tudo o que se segue fica na auditoria como feito pelo administrador
    CALL pr_definir_utilizador(v_admin);

    -- 1. Usar o catálogo inicial.
    SELECT id INTO STRICT v_coroa FROM tipo_trabalho WHERE nome = 'Coroa' AND ativo;
    SELECT id INTO STRICT v_protese FROM tipo_trabalho WHERE nome = 'Prótese Parcial Removível' AND ativo;

    -- 2. Uma colaboradora do laboratório (mesma password provisória do administrador)
    v_colab := fn_utilizador_crud(
        p_operacao      => 'CREATE',
        p_id            => NULL,
        p_cargo_id      => (SELECT id FROM cargo WHERE designacao = 'Colaborador'),
        p_nome          => 'Ana Colaboradora',
        p_email         => 'ana@dentallab.local',
        p_password_hash => '$2a$12$VAqXKiYsU6rR5iw1ehHsvOvic9icZwiAWc7.BPIrkquswaOaC4a6O',
        p_aprovado_por  => v_admin);

    -- 3. Uma clínica que se registou sozinha e foi aprovada (hash bcrypt de "Clinica#2026")
    v_cliente := fn_registar_clinica(
        'Clínica de Teste', '509990010', 'Rua de Teste 1, Viseu', '232000000',
        'clinica.teste@dentallab.local',
        '$2b$12$dUE1itVp/hrHPoqlDIMIpexj2nFpt2RvqLtlN0f9H5iiigkWRHiv.');
    SELECT id INTO v_clinica FROM utilizador WHERE cliente_id = v_cliente;
    PERFORM fn_aprovar_utilizador(v_clinica, v_admin);

    -- 4. A clínica faz duas ordens (o trigger T4 avisa o administrador)
    CALL pr_definir_utilizador(v_clinica);

    v_ordem1 := fn_ordem_trabalho_crud(
        p_operacao                => 'CREATE',
        p_id                      => NULL,
        p_cliente_id              => v_cliente,
        p_criado_por              => v_clinica,
        p_nome_medico_responsavel => 'Dr. João Silva',
        p_nome_paciente           => 'Maria Santos',
        p_sexo_paciente           => 'F',
        p_idade_paciente          => 54::smallint,
        p_natureza                => 'FISICO');
    PERFORM fn_trabalho_crud('CREATE', NULL, v_ordem1, v_coroa, p_cor => 'A2', p_dentes => ARRAY[11, 21]::smallint[]);

    v_ordem2 := fn_ordem_trabalho_crud(
        p_operacao                => 'CREATE',
        p_id                      => NULL,
        p_cliente_id              => v_cliente,
        p_criado_por              => v_clinica,
        p_nome_medico_responsavel => 'Dra. Rita Costa',
        p_nome_paciente           => 'Carlos Pereira',
        p_sexo_paciente           => 'M',
        p_idade_paciente          => 67::smallint,
        p_natureza                => 'FISICO');
    PERFORM fn_trabalho_crud('CREATE', NULL, v_ordem2, v_protese, p_dentes => ARRAY[36, 37]::smallint[]);

    -- 5. O administrador aceita a primeira ordem (o trigger T3 avisa a clínica)
    CALL pr_aceitar_ordem(v_ordem1, v_admin, current_date + 10);

    RAISE NOTICE 'Dados de exemplo criados: ordens % (aceite) e % (em avaliação).', v_ordem1, v_ordem2;
END
$$;

-- =====================================================================
-- 2. Dados para a demonstração
-- =====================================================================

-- Uma ajuda só para este ficheiro (pg_temp: desaparece no fim da sessão):
-- o colaborador inicia e conclui, pela ordem, as próximas "p_quantas" etapas do trabalho.
-- As etapas seguem a ordem do tipo de trabalho, como na aplicação.
CREATE OR REPLACE PROCEDURE pg_temp.pr_exemplo_fazer_etapas(
    p_trabalho_id bigint,
    p_quantas     integer,
    p_colaborador bigint)
LANGUAGE plpgsql
AS $BODY$
DECLARE
    v_etapa bigint;
BEGIN
    FOR v_etapa IN
        SELECT id FROM etapa_trabalho
        WHERE trabalho_id = p_trabalho_id AND data_conclusao IS NULL
        ORDER BY ordem
        LIMIT p_quantas
    LOOP
        CALL pr_iniciar_etapa(v_etapa, p_colaborador);
        CALL pr_concluir_etapa(v_etapa, p_colaborador);
    END LOOP;
END;
$BODY$;

DO $$
DECLARE
    v_admin    bigint;
    v_ana      bigint;
    v_bruno    bigint;
    v_carla    bigint;
    v_teste    bigint;   -- a Clínica de Teste (da parte 1) e a sua conta
    v_c_teste  bigint;
    v_sorriso  bigint;   -- a Clínica Sorriso e a sua conta
    v_c_sorriso bigint;
    v_mendes   bigint;   -- o consultório que ainda espera aprovação
    v_ordem    bigint;
    v_trabalho bigint;
    v_etapa    bigint;
    -- o dia de hoje em Portugal e uma próxima consulta daqui a duas semanas
    v_hoje     date := (now() AT TIME ZONE 'Europe/Lisbon')::date;
    v_consulta date := (now() AT TIME ZONE 'Europe/Lisbon')::date + 14;
BEGIN
    IF EXISTS (SELECT 1 FROM utilizador WHERE email = 'clinica.sorriso@dentallab.local') THEN
        RAISE NOTICE 'Os dados da demonstração já existem. Nada a fazer.';
        RETURN;
    END IF;

    SELECT id INTO STRICT v_admin FROM utilizador WHERE email = 'admin@dentallab.local';
    SELECT id INTO STRICT v_ana FROM utilizador WHERE email = 'ana@dentallab.local';
    SELECT id, cliente_id INTO STRICT v_c_teste, v_teste
    FROM utilizador WHERE email = 'clinica.teste@dentallab.local';
    CALL pr_definir_utilizador(v_admin);

    -- 2.1 Mais dois colaboradores. A Carla fica ausente no fim (férias): não recebe etapas novas.
    v_bruno := fn_utilizador_crud(
        p_operacao      => 'CREATE',
        p_id            => NULL,
        p_cargo_id      => (SELECT id FROM cargo WHERE designacao = 'Colaborador'),
        p_nome          => 'Bruno Marques',
        p_email         => 'bruno@dentallab.local',
        p_password_hash => '$2a$12$VAqXKiYsU6rR5iw1ehHsvOvic9icZwiAWc7.BPIrkquswaOaC4a6O',
        p_aprovado_por  => v_admin);
    v_carla := fn_utilizador_crud(
        p_operacao      => 'CREATE',
        p_id            => NULL,
        p_cargo_id      => (SELECT id FROM cargo WHERE designacao = 'Colaborador'),
        p_nome          => 'Carla Nunes',
        p_email         => 'carla@dentallab.local',
        p_password_hash => '$2a$12$VAqXKiYsU6rR5iw1ehHsvOvic9icZwiAWc7.BPIrkquswaOaC4a6O',
        p_aprovado_por  => v_admin);

    -- 2.2 Mais duas clínicas: uma aprovada e outra que ainda espera pelo administrador
    v_sorriso := fn_registar_clinica(
        'Clínica Sorriso Viseu', '509990028', 'Avenida da Europa 45, Viseu', '232410520',
        'clinica.sorriso@dentallab.local',
        '$2b$12$dUE1itVp/hrHPoqlDIMIpexj2nFpt2RvqLtlN0f9H5iiigkWRHiv.');
    SELECT id INTO v_c_sorriso FROM utilizador WHERE cliente_id = v_sorriso;
    PERFORM fn_aprovar_utilizador(v_c_sorriso, v_admin);

    v_mendes := fn_registar_clinica(
        'Consultório Dr. Mendes', '230001236', 'Rua Direita 12, Mangualde', '232620110',
        'consultorio.mendes@dentallab.local',
        '$2b$12$dUE1itVp/hrHPoqlDIMIpexj2nFpt2RvqLtlN0f9H5iiigkWRHiv.');

    -- 2.3 As encomendas. Cada uma é feita pela clínica (como na aplicação)
    --     e depois o laboratório trata dela.

    -- a) Em avaliação: encomenda digital da Sorriso, ainda por aceitar
    CALL pr_definir_utilizador(v_c_sorriso);
    PERFORM fn_criar_encomenda(v_sorriso, v_c_sorriso, 'Dra. Inês Duarte',
        p_nome_paciente => 'Tiago Lopes', p_sexo_paciente => 'M', p_idade_paciente => 41::smallint,
        p_data_proxima_consulta => v_consulta, p_natureza => 'DIGITAL',
        p_observacoes => 'Sorriso a planear antes das facetas.',
        p_trabalhos => jsonb_build_array(jsonb_build_object(
            'tipo_trabalho_id', (SELECT id FROM tipo_trabalho WHERE nome = 'Planeamento Digital DSD'),
            'dentes', jsonb_build_array(12, 11, 21, 22))));

    -- b) Por iniciar: aceite, com a primeira etapa já atribuída ao Bruno (ainda não começou)
    v_ordem := fn_criar_encomenda(v_sorriso, v_c_sorriso, 'Dra. Inês Duarte',
        p_nome_paciente => 'Helena Ramos', p_sexo_paciente => 'F', p_idade_paciente => 36::smallint,
        p_data_proxima_consulta => v_consulta, p_natureza => 'FISICO',
        p_trabalhos => jsonb_build_array(jsonb_build_object(
            'tipo_trabalho_id', (SELECT id FROM tipo_trabalho WHERE nome = 'Faceta'),
            'cor', 'BL2', 'dentes', jsonb_build_array(11, 21))));
    CALL pr_aceitar_ordem(v_ordem, v_admin, v_hoje + 12);
    SELECT e.id INTO v_etapa FROM etapa_trabalho e JOIN trabalho t ON t.id = e.trabalho_id
    WHERE t.ordem_trabalho_id = v_ordem ORDER BY e.ordem LIMIT 1;
    CALL pr_definir_utilizador(v_admin);
    PERFORM fn_etapa_trabalho_crud(p_operacao => 'UPDATE', p_id => v_etapa, p_responsavel_id => v_bruno);

    -- c) Em processamento, com dois trabalhos de pessoas diferentes (Ana e Bruno)
    CALL pr_definir_utilizador(v_c_teste);
    v_ordem := fn_criar_encomenda(v_teste, v_c_teste, 'Dr. João Silva',
        p_nome_paciente => 'António Ferreira', p_sexo_paciente => 'M', p_idade_paciente => 59::smallint,
        p_data_proxima_consulta => v_consulta, p_natureza => 'FISICO',
        p_trabalhos => jsonb_build_array(
            jsonb_build_object('tipo_trabalho_id', (SELECT id FROM tipo_trabalho WHERE nome = 'Ponte'),
                               'cor', 'A3', 'dentes', jsonb_build_array(14, 15, 16)),
            jsonb_build_object('tipo_trabalho_id', (SELECT id FROM tipo_trabalho WHERE nome = 'Coroa'),
                               'cor', 'A3', 'dentes', jsonb_build_array(24))));
    CALL pr_aceitar_ordem(v_ordem, v_admin, v_hoje + 8);
    SELECT id INTO v_trabalho FROM trabalho WHERE ordem_trabalho_id = v_ordem ORDER BY id LIMIT 1;
    CALL pg_temp.pr_exemplo_fazer_etapas(v_trabalho, 2, v_ana);
    SELECT id INTO v_etapa FROM etapa_trabalho
    WHERE trabalho_id = v_trabalho AND data_conclusao IS NULL ORDER BY ordem LIMIT 1;
    CALL pr_iniciar_etapa(v_etapa, v_ana);
    SELECT id INTO v_trabalho FROM trabalho WHERE ordem_trabalho_id = v_ordem ORDER BY id DESC LIMIT 1;
    SELECT id INTO v_etapa FROM etapa_trabalho
    WHERE trabalho_id = v_trabalho ORDER BY ordem LIMIT 1;
    CALL pr_iniciar_etapa(v_etapa, v_bruno);
    -- a nota de transição fica nas notas do trabalho; a etapa seguinte fica com o Bruno
    CALL pr_concluir_etapa(v_etapa, v_bruno, p_atribuicao => 'eu',
        p_nota => 'Modelos recebidos em bom estado. Seguir para a análise técnica.');

    -- d) Em espera, com o motivo
    CALL pr_definir_utilizador(v_c_teste);
    v_ordem := fn_criar_encomenda(v_teste, v_c_teste, 'Dra. Rita Costa',
        p_nome_paciente => 'Fernanda Lima', p_sexo_paciente => 'F', p_idade_paciente => 72::smallint,
        p_data_proxima_consulta => v_consulta, p_natureza => 'FISICO',
        p_trabalhos => jsonb_build_array(jsonb_build_object(
            'tipo_trabalho_id', (SELECT id FROM tipo_trabalho WHERE nome = 'Prótese Total'),
            'dentes', jsonb_build_array(11, 12, 13, 21, 22, 23))));
    CALL pr_aceitar_ordem(v_ordem, v_admin, v_hoje + 15);
    SELECT id INTO v_trabalho FROM trabalho WHERE ordem_trabalho_id = v_ordem;
    CALL pg_temp.pr_exemplo_fazer_etapas(v_trabalho, 1, v_carla);
    CALL pr_mudar_estado_ordem(v_ordem, v_admin, 'Em espera',
        'A aguardar a nova impressão da arcada superior.');

    -- e) Em prova: a clínica está a provar a coroa no paciente
    CALL pr_definir_utilizador(v_c_sorriso);
    v_ordem := fn_criar_encomenda(v_sorriso, v_c_sorriso, 'Dr. Paulo Matos',
        p_nome_paciente => 'Sofia Martins', p_sexo_paciente => 'F', p_idade_paciente => 28::smallint,
        p_data_proxima_consulta => v_consulta, p_natureza => 'FISICO',
        p_trabalhos => jsonb_build_array(jsonb_build_object(
            'tipo_trabalho_id', (SELECT id FROM tipo_trabalho WHERE nome = 'Coroa'),
            'cor', 'A1', 'dentes', jsonb_build_array(36))));
    -- prazo daqui a 2 dias: aparece no cartão "Próx. do Prazo" do painel
    CALL pr_aceitar_ordem(v_ordem, v_admin, v_hoje + 2);
    SELECT id INTO v_trabalho FROM trabalho WHERE ordem_trabalho_id = v_ordem;
    CALL pg_temp.pr_exemplo_fazer_etapas(v_trabalho, 2, v_ana);
    SELECT id INTO v_etapa FROM etapa_trabalho
    WHERE trabalho_id = v_trabalho AND data_conclusao IS NULL ORDER BY ordem LIMIT 1;
    CALL pr_iniciar_etapa(v_etapa, v_ana);
    CALL pr_concluir_etapa(v_etapa, v_ana, p_destino => 'prova',
        p_nota => 'Enceramento pronto para a prova em boca.');

    -- f) Atrasada: em processamento, com o prazo já passado (o laboratório mudou o prazo)
    CALL pr_definir_utilizador(v_c_teste);
    v_ordem := fn_criar_encomenda(v_teste, v_c_teste, 'Dr. João Silva',
        p_nome_paciente => 'Manuel Sousa', p_sexo_paciente => 'M', p_idade_paciente => 63::smallint,
        p_data_proxima_consulta => v_consulta, p_natureza => 'FISICO',
        p_trabalhos => jsonb_build_array(jsonb_build_object(
            'tipo_trabalho_id', (SELECT id FROM tipo_trabalho WHERE nome = 'Onlay / Inlay'),
            'cor', 'A2', 'dentes', jsonb_build_array(46))));
    CALL pr_aceitar_ordem(v_ordem, v_admin, v_hoje + 2);
    SELECT id INTO v_trabalho FROM trabalho WHERE ordem_trabalho_id = v_ordem;
    CALL pg_temp.pr_exemplo_fazer_etapas(v_trabalho, 3, v_bruno);
    SELECT id INTO v_etapa FROM etapa_trabalho
    WHERE trabalho_id = v_trabalho AND data_conclusao IS NULL ORDER BY ordem LIMIT 1;
    CALL pr_iniciar_etapa(v_etapa, v_bruno);
    CALL pr_definir_utilizador(v_admin);
    PERFORM fn_ordem_trabalho_crud(p_operacao => 'UPDATE', p_id => v_ordem,
        p_prazo_entrega => v_hoje - 3);

    -- g) Concluída: todas as etapas feitas (a BD muda a ordem para "Concluído" sozinha)
    CALL pr_definir_utilizador(v_c_sorriso);
    v_ordem := fn_criar_encomenda(v_sorriso, v_c_sorriso, 'Dra. Inês Duarte',
        p_nome_paciente => 'Ricardo Alves', p_sexo_paciente => 'M', p_idade_paciente => 47::smallint,
        p_data_proxima_consulta => v_consulta, p_natureza => 'DIGITAL',
        p_trabalhos => jsonb_build_array(jsonb_build_object(
            'tipo_trabalho_id', (SELECT id FROM tipo_trabalho WHERE nome = 'Guia Cirúrgico'),
            'dentes', jsonb_build_array(45))));
    CALL pr_aceitar_ordem(v_ordem, v_admin, v_hoje + 5);
    SELECT id INTO v_trabalho FROM trabalho WHERE ordem_trabalho_id = v_ordem;
    CALL pg_temp.pr_exemplo_fazer_etapas(v_trabalho, 99, v_bruno);

    -- h) Entregue: concluída e já entregue à clínica
    CALL pr_definir_utilizador(v_c_teste);
    v_ordem := fn_criar_encomenda(v_teste, v_c_teste, 'Dra. Rita Costa',
        p_nome_paciente => 'Joana Pinto', p_sexo_paciente => 'F', p_idade_paciente => 33::smallint,
        p_data_proxima_consulta => v_consulta, p_natureza => 'FISICO',
        p_trabalhos => jsonb_build_array(jsonb_build_object(
            'tipo_trabalho_id', (SELECT id FROM tipo_trabalho WHERE nome = 'Coroa'),
            'cor', 'A2', 'dentes', jsonb_build_array(11))));
    CALL pr_aceitar_ordem(v_ordem, v_admin, v_hoje + 4);
    SELECT id INTO v_trabalho FROM trabalho WHERE ordem_trabalho_id = v_ordem;
    CALL pg_temp.pr_exemplo_fazer_etapas(v_trabalho, 4, v_carla);
    CALL pg_temp.pr_exemplo_fazer_etapas(v_trabalho, 99, v_ana);
    CALL pr_mudar_estado_ordem(v_ordem, v_admin, 'Entregue');

    -- 2.4 A Carla vai de férias: fica ausente
    CALL pr_definir_utilizador(v_admin);
    PERFORM fn_utilizador_crud(p_operacao => 'UPDATE', p_id => v_carla, p_ausente => true);

    -- 2.5 A Sorriso pede para mudar o telefone (fica por decidir, em Clientes)
    CALL pr_definir_utilizador(v_c_sorriso);
    PERFORM fn_pedir_alteracao_cliente(v_sorriso, v_c_sorriso, p_telefone => '232410599');

    RAISE NOTICE 'Dados da demonstração criados: 3 colaboradores, 3 clínicas e encomendas em todos os estados.';
END
$$;
