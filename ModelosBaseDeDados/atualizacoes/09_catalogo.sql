-- Atualização 09, depois da 06. Substitui a natureza e a sequência dos nove tipos do catálogo.
-- Conserva os IDs de exemplo e as etapas já copiadas para os trabalhos.
BEGIN;

UPDATE tipo_trabalho SET nome = 'Coroa', descricao = NULL
WHERE nome = 'Coroa em zircónia' AND descricao = 'Coroa unitária fresada'
  AND NOT EXISTS (SELECT 1 FROM tipo_trabalho WHERE nome = 'Coroa');

UPDATE tipo_trabalho SET nome = 'Prótese Parcial Removível'
WHERE nome = 'Prótese parcial removível'
  AND NOT EXISTS (SELECT 1 FROM tipo_trabalho WHERE nome = 'Prótese Parcial Removível');

-- Reutilizar as etapas de demonstração equivalentes, sem criar duplicados.
UPDATE etapa e SET nome = mapa.novo
FROM (VALUES
    ('Modelos em gesso', 'Gesso'),
    ('Desenho digital (CAD)', 'Modelação CAD'),
    ('Fresagem (CAM)', 'Fresagem'),
    ('Controlo de qualidade', 'Controlo de Qualidade')
) AS mapa(antigo, novo)
WHERE e.nome = mapa.antigo
  AND NOT EXISTS (SELECT 1 FROM etapa WHERE nome = mapa.novo)
  AND NOT EXISTS (
      SELECT 1 FROM etapa_tipo_trabalho et JOIN tipo_trabalho t ON t.id = et.tipo_trabalho_id
      WHERE et.etapa_id = e.id AND t.nome NOT IN ('Coroa', 'Prótese Parcial Removível')
  );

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

COMMIT;
