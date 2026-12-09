-- =====================================================================
-- Atualização 03 — números do painel do laboratório (vista vw_resumo_ordens)
--
-- Para quem já tem a BD criada com o script_completo.sql anterior (no PC ou no Supabase),
-- depois das atualizações 01 e 02. Uma BD nova, criada com o script_completo.sql atual, já tem tudo.
-- Correr uma só vez, inteiro (no pgAdmin: Query Tool → F5; no Supabase: SQL Editor → Run).
-- =====================================================================

BEGIN;

-- Resumo das ordens para o painel (Dashboard) do site: devolve sempre uma linha.
CREATE OR REPLACE VIEW vw_resumo_ordens AS
SELECT
    count(*) FILTER (WHERE o.estado = 'Em avaliação') AS por_receber,
    count(*) FILTER (WHERE o.estado IN ('Por iniciar', 'Em processamento', 'Em prova')) AS em_producao,
    count(*) FILTER (WHERE o.estado = 'Em espera') AS em_espera,
    count(*) FILTER (
        WHERE o.estado IN ('Concluído', 'Entregue')
          AND date_trunc('month', o.data_conclusao AT TIME ZONE 'Europe/Lisbon')
            = date_trunc('month', now() AT TIME ZONE 'Europe/Lisbon')
    ) AS concluidas_mes,
    count(*) FILTER (
        WHERE o.estado NOT IN ('Concluído', 'Entregue', 'Rejeitado')
          AND o.dias_para_prazo BETWEEN 0 AND 3
    ) AS perto_prazo,
    count(*) FILTER (
        WHERE o.estado NOT IN ('Concluído', 'Entregue', 'Rejeitado')
          AND o.dias_para_prazo < 0
    ) AS atrasadas
FROM vw_ordem_trabalho o;

COMMIT;
