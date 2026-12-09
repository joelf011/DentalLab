-- =====================================================================
-- ABD — Lab CD (DentalLab) — 06. Dados iniciais
-- Origem: modelofisico.sql. Corre depois dos triggers, por isso a criação
-- do administrador já fica no registo de auditoria.
-- =====================================================================


INSERT INTO cargo (designacao) VALUES
    ('Administrador'),
    ('Colaborador'),
    ('Cliente');

-- Estados visíveis pela clínica (sugeridos pela cliente)
INSERT INTO estado_ordem (designacao) VALUES
    ('Em avaliação'),
    ('Rejeitado'),
    ('Por iniciar'),
    ('Em processamento'),
    ('Em espera'),
    ('Em prova'),
    ('Concluído'),
    ('Entregue');

INSERT INTO tipo_ficheiro (designacao) VALUES
    ('STL'),
    ('Fotografia'),
    ('Documento'),
    ('Outro');

-- Administrador pré-configurado (único utilizador criado pelo script).
-- Password provisória: Admin#2026 (hash bcrypt), a alterar no primeiro login.
-- Como não há quem o aprove, fica aprovado por si próprio.
INSERT INTO utilizador (cargo_id, nome, email, password_hash, password_temporaria)
SELECT c.id, 'Administrador', 'admin@dentallab.local',
       '$2a$12$VAqXKiYsU6rR5iw1ehHsvOvic9icZwiAWc7.BPIrkquswaOaC4a6O', TRUE
FROM cargo c
WHERE c.designacao = 'Administrador';

UPDATE utilizador
SET aprovado_por = id, data_aprovacao = now()
WHERE lower(email) = 'admin@dentallab.local';

INSERT INTO laboratorio (nome) VALUES ('Laboratório Catarina Domingos');

-- Catálogo de frontend/web/src/laboratoryCatalog.ts.
-- As etapas comuns são partilhadas, mas cada tipo guarda a sua própria sequência.
DO $$
DECLARE
    v_unitaria text[] := ARRAY['Receção', 'Análise Técnica', 'Enceramento', 'Fundição / Fresagem',
                               'Acabamento', 'Controlo de Qualidade', 'Embalagem / Expedição'];
    v_digital text[] := ARRAY['Receção de Ficheiros', 'Modelação CAD', 'Revisão / Aprovação',
                              'Fresagem', 'Acabamento Digital', 'Expedição'];
    v_removivel text[] := ARRAY['Receção', 'Gesso', 'Estrutura Metálica', 'Montagem de Dentes',
                                'Prova', 'Acabamento', 'Expedição'];
    v_tipo record;
    v_id bigint;
    v_etapas bigint[];
BEGIN
    INSERT INTO etapa (nome)
    SELECT DISTINCT nome FROM unnest(v_unitaria || v_digital || v_removivel) AS e(nome)
    ORDER BY nome
    ON CONFLICT (nome) DO NOTHING;

    FOR v_tipo IN
        SELECT * FROM (VALUES
            ('Coroa',                    'FISICO',  v_unitaria),
            ('Ponte',                    'FISICO',  v_unitaria),
            ('Guia Cirúrgico',           'DIGITAL', v_digital),
            ('Prótese Parcial Removível','FISICO',  v_removivel),
            ('Faceta',                   'FISICO',  v_unitaria),
            ('Onlay / Inlay',            'FISICO',  v_unitaria),
            ('Prótese Total',            'FISICO',  v_removivel),
            ('Planeamento Digital DSD',  'DIGITAL', v_digital),
            ('Mock-up Digital',          'DIGITAL', v_digital)
        ) AS tipos(nome, natureza, etapas)
    LOOP
        INSERT INTO tipo_trabalho (nome, natureza) VALUES (v_tipo.nome, v_tipo.natureza)
        ON CONFLICT (nome) DO UPDATE SET natureza = EXCLUDED.natureza
        RETURNING id INTO v_id;

        SELECT array_agg(e.id ORDER BY lista.ordem) INTO v_etapas
        FROM unnest(v_tipo.etapas) WITH ORDINALITY AS lista(nome, ordem)
        JOIN etapa e ON e.nome = lista.nome;

        CALL pr_definir_etapas_tipo_trabalho(v_id, v_etapas);
    END LOOP;
END;
$$;
