-- =====================================================================
-- ABD — Lab CD (DentalLab) — Script completo de criação da base de dados
-- Tabelas, vistas, funções, procedimentos, triggers e dados iniciais.
--
-- GERADO AUTOMATICAMENTE por sql/juntar.py: não editar aqui,
-- editar os ficheiros 01 a 06 e voltar a correr o juntar.py.
--
-- Como usar (PostgreSQL 12 ou mais recente):
--   1. No pgAdmin, criar uma base de dados vazia: abd_lab_cd
--   2. Abrir o Query Tool nessa base de dados, abrir este ficheiro e correr tudo (F5).
-- Corre numa só transação: se alguma coisa falhar, não fica nada criado.
-- =====================================================================

BEGIN;


-- #####################################################################
-- 01_tabelas.sql
-- #####################################################################

-- =====================================================================
-- ABD — Lab CD (DentalLab) — 01. Tabelas e índices
-- Laboratório de Prótese Dentária Catarina Domingos
--
-- Origem: DentalLab/ModelosBaseDeDados/modelofisico.sql
--         + alteracoes/001_alteracao_cliente.sql
--
-- Convenções:
--   * snake_case, nomes de tabela no singular
--   * chaves primárias BIGINT GENERATED ALWAYS AS IDENTITY
--   * datas/horas em TIMESTAMPTZ
--   * nunca se apaga: catálogos e utilizadores usam "ativo";
--     dados operacionais usam "eliminado_em" (soft delete).
--     Todas as FK usam ON DELETE RESTRICT (comportamento por omissão).
-- =====================================================================

-- ---------------------------------------------------------------------
-- Tabelas de referência (lookup)
-- ---------------------------------------------------------------------

CREATE TABLE cargo (
    id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    designacao  VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE estado_ordem (
    id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    designacao  VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE tipo_ficheiro (
    id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    designacao  VARCHAR(50) NOT NULL UNIQUE
);

-- ---------------------------------------------------------------------
-- Clientes e utilizadores
-- ---------------------------------------------------------------------

-- Entidade faturada (clínica, médico dentista ou grupo de clínicas).
-- nif guarda o NIPC (empresa) ou o NIF (consultório em nome individual):
-- ambos têm 9 dígitos.
CREATE TABLE cliente (
    id                BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome              VARCHAR(150) NOT NULL,
    nif               CHAR(9)      NOT NULL UNIQUE,
    morada_faturacao  VARCHAR(255),
    email             VARCHAR(254),
    telefone          VARCHAR(20),
    ativo             BOOLEAN      NOT NULL DEFAULT TRUE,
    criado_em         TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_cliente_nif CHECK (nif ~ '^[0-9]{9}$')
);

-- Admin e Colaborador: cliente_id NULL (internos do laboratório).
-- Cliente: cada clínica é um utilizador ligado ao respetivo cliente.
-- Contas criadas pela própria clínica ficam pendentes (data_aprovacao NULL)
-- até o Admin as aprovar; contas criadas pelo Admin são aprovadas logo.
-- Uma conta recusada ou desativada fica com ativo = FALSE e pode ser
-- reativada pelo Admin (o email continua reservado para essa conta).
CREATE TABLE utilizador (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cargo_id        BIGINT       NOT NULL REFERENCES cargo (id),
    cliente_id      BIGINT       REFERENCES cliente (id),
    nome            VARCHAR(150) NOT NULL,
    email           VARCHAR(254) NOT NULL,
    password_hash   VARCHAR(255) NOT NULL,
    -- obriga a definir nova password no próximo login
    password_temporaria  BOOLEAN NOT NULL DEFAULT FALSE,
    ativo           BOOLEAN      NOT NULL DEFAULT TRUE,
    -- pessoa do laboratório ausente (férias, baixa): não recebe etapas novas
    ausente         BOOLEAN      NOT NULL DEFAULT FALSE,
    aprovado_por    BIGINT       REFERENCES utilizador (id),
    data_aprovacao  TIMESTAMPTZ,
    criado_em       TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_utilizador_aprovacao CHECK (
        (aprovado_por IS NULL) = (data_aprovacao IS NULL)
    )
);

CREATE UNIQUE INDEX uq_utilizador_email ON utilizador (lower(email));
CREATE INDEX ix_utilizador_cargo        ON utilizador (cargo_id);
CREATE INDEX ix_utilizador_cliente      ON utilizador (cliente_id);
CREATE INDEX ix_utilizador_aprovado_por ON utilizador (aprovado_por);
-- contas à espera de aprovação do Admin
CREATE INDEX ix_utilizador_pendente     ON utilizador (criado_em)
    WHERE data_aprovacao IS NULL AND ativo;

-- ---------------------------------------------------------------------
-- Modelos de trabalho (geridos pelo Admin)
-- ---------------------------------------------------------------------

CREATE TABLE tipo_trabalho (
    id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome       VARCHAR(100) NOT NULL UNIQUE,
    descricao  TEXT,
    ativo      BOOLEAN      NOT NULL DEFAULT TRUE
);

CREATE TABLE etapa (
    id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome       VARCHAR(100) NOT NULL UNIQUE,
    descricao  TEXT,
    ativa      BOOLEAN      NOT NULL DEFAULT TRUE
);

-- Lista ordenada de etapas de cada tipo de trabalho (modelo gerido pelo Admin).
-- A mesma etapa pode repetir-se (ex.: duas provas).
-- Exceção ao soft delete: é configuração, não histórico. Ao editar, o backend
-- substitui a lista inteira numa transação; os trabalhos já criados guardam
-- a sua cópia em etapa_trabalho e a alteração fica em registo_auditoria.
CREATE TABLE etapa_tipo_trabalho (
    tipo_trabalho_id  BIGINT   NOT NULL REFERENCES tipo_trabalho (id),
    ordem             SMALLINT NOT NULL CHECK (ordem > 0),
    etapa_id          BIGINT   NOT NULL REFERENCES etapa (id),
    -- DEFERRABLE para o Admin poder reordenar etapas numa só transação
    CONSTRAINT pk_etapa_tipo_trabalho PRIMARY KEY (tipo_trabalho_id, ordem)
        DEFERRABLE INITIALLY DEFERRED
);

CREATE INDEX ix_etapa_tipo_trabalho_etapa ON etapa_tipo_trabalho (etapa_id);

-- ---------------------------------------------------------------------
-- Ordens de trabalho (encomendas)
-- ---------------------------------------------------------------------

CREATE TABLE ordem_trabalho (
    id                       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cliente_id               BIGINT       NOT NULL REFERENCES cliente (id),
    criado_por               BIGINT       NOT NULL REFERENCES utilizador (id),
    aceite_por               BIGINT       REFERENCES utilizador (id),
    estado_ordem_id          BIGINT       NOT NULL REFERENCES estado_ordem (id),
    nome_medico_responsavel  VARCHAR(150) NOT NULL,
    nome_paciente            VARCHAR(150),
    sexo_paciente            CHAR(1),
    idade_paciente           SMALLINT,
    data_proxima_consulta    DATE,
    observacoes              TEXT,
    prazo_entrega            DATE,
    data_criacao             TIMESTAMPTZ  NOT NULL DEFAULT now(),
    data_aceitacao           TIMESTAMPTZ,
    data_inicio              TIMESTAMPTZ,
    data_conclusao           TIMESTAMPTZ,
    data_entrega             TIMESTAMPTZ,
    -- obrigatório (validado no backend) quando o estado é "Em espera"
    motivo_espera            TEXT,
    motivo_rejeicao          TEXT,
    eliminado_em             TIMESTAMPTZ,
    -- a encomenda é física ou digital (a clínica escolhe ao criar)
    natureza                 VARCHAR(10)  NOT NULL,
    CONSTRAINT ck_ordem_sexo  CHECK (sexo_paciente IN ('M', 'F')),
    CONSTRAINT ck_ordem_natureza CHECK (natureza IN ('FISICO', 'DIGITAL')),
    CONSTRAINT ck_ordem_idade CHECK (idade_paciente BETWEEN 0 AND 130),
    -- na aceitação é obrigatório o prazo e quem aceitou
    CONSTRAINT ck_ordem_aceitacao CHECK (
        data_aceitacao IS NULL
        OR (aceite_por IS NOT NULL AND prazo_entrega IS NOT NULL)
    )
);

CREATE INDEX ix_ordem_cliente     ON ordem_trabalho (cliente_id);
CREATE INDEX ix_ordem_criado_por  ON ordem_trabalho (criado_por);
CREATE INDEX ix_ordem_aceite_por  ON ordem_trabalho (aceite_por);
CREATE INDEX ix_ordem_estado      ON ordem_trabalho (estado_ordem_id);
-- listagem de trabalhos a executar ordenada por data limite
CREATE INDEX ix_ordem_prazo       ON ordem_trabalho (prazo_entrega)
    WHERE eliminado_em IS NULL;

-- Material que a clínica envia para o laboratório (ex.: molde em gesso)
CREATE TABLE material_recebido (
    id                 BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ordem_trabalho_id  BIGINT      NOT NULL REFERENCES ordem_trabalho (id),
    descricao          TEXT        NOT NULL,
    observacoes        TEXT,
    data_registo       TIMESTAMPTZ NOT NULL DEFAULT now(),
    data_rececao       TIMESTAMPTZ,
    eliminado_em       TIMESTAMPTZ
);

CREATE INDEX ix_material_recebido_ordem ON material_recebido (ordem_trabalho_id);

-- ---------------------------------------------------------------------
-- Trabalhos
-- ---------------------------------------------------------------------

-- As datas de início e fim pertencem à ordem; o progresso interno de cada
-- trabalho é dado pelas suas etapas (etapa_trabalho).
CREATE TABLE trabalho (
    id                 BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ordem_trabalho_id  BIGINT      NOT NULL REFERENCES ordem_trabalho (id),
    tipo_trabalho_id   BIGINT      NOT NULL REFERENCES tipo_trabalho (id),
    -- escala VITA (ex.: A1, A3.5, D4) ou 3D-Master (ex.: 2M2); lista sugerida na app
    cor                VARCHAR(10),
    eliminado_em       TIMESTAMPTZ
);

CREATE INDEX ix_trabalho_ordem ON trabalho (ordem_trabalho_id);
CREATE INDEX ix_trabalho_tipo  ON trabalho (tipo_trabalho_id);

-- Odontograma: dentes intervencionados em cada trabalho (numeração FDI:
-- permanentes 11–48, decíduos 51–85)
CREATE TABLE trabalho_dente (
    trabalho_id  BIGINT   NOT NULL REFERENCES trabalho (id),
    numero_fdi   SMALLINT NOT NULL,
    PRIMARY KEY (trabalho_id, numero_fdi),
    CONSTRAINT ck_trabalho_dente_fdi CHECK (
        (numero_fdi / 10 BETWEEN 1 AND 4 AND numero_fdi % 10 BETWEEN 1 AND 8)
     OR (numero_fdi / 10 BETWEEN 5 AND 8 AND numero_fdi % 10 BETWEEN 1 AND 5)
    )
);

-- Cópia das etapas do tipo de trabalho no momento da criação do trabalho.
-- Alterações posteriores ao modelo (etapa_tipo_trabalho) não afetam
-- trabalhos já criados. Etapa atual = primeira etapa por concluir.
CREATE TABLE etapa_trabalho (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    trabalho_id     BIGINT       NOT NULL REFERENCES trabalho (id),
    etapa_id        BIGINT       REFERENCES etapa (id),
    nome            VARCHAR(100) NOT NULL,
    ordem           SMALLINT     NOT NULL CHECK (ordem > 0),
    responsavel_id  BIGINT       REFERENCES utilizador (id),
    data_inicio     TIMESTAMPTZ,
    data_conclusao  TIMESTAMPTZ,
    CONSTRAINT uq_etapa_trabalho_ordem UNIQUE (trabalho_id, ordem),
    CONSTRAINT ck_etapa_trabalho_inicio CHECK (
        data_inicio IS NULL OR responsavel_id IS NOT NULL
    ),
    CONSTRAINT ck_etapa_trabalho_conclusao CHECK (
        data_conclusao IS NULL OR data_inicio IS NOT NULL
    )
);

CREATE INDEX ix_etapa_trabalho_etapa       ON etapa_trabalho (etapa_id);
CREATE INDEX ix_etapa_trabalho_responsavel ON etapa_trabalho (responsavel_id);
CREATE INDEX ix_etapa_trabalho_pendente    ON etapa_trabalho (trabalho_id, ordem)
    WHERE data_conclusao IS NULL;

-- ---------------------------------------------------------------------
-- Documentação e comunicação
-- Associado à ordem  -> partilhado entre clínica e laboratório
-- Associado ao trabalho -> interno do laboratório
-- ---------------------------------------------------------------------

CREATE TABLE ficheiro (
    id                 BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tipo_ficheiro_id   BIGINT       NOT NULL REFERENCES tipo_ficheiro (id),
    ordem_trabalho_id  BIGINT       REFERENCES ordem_trabalho (id),
    trabalho_id        BIGINT       REFERENCES trabalho (id),
    carregado_por      BIGINT       NOT NULL REFERENCES utilizador (id),
    nome               VARCHAR(255) NOT NULL,
    localizacao        TEXT         NOT NULL,
    data_carregamento  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    eliminado_em       TIMESTAMPTZ,
    -- anexo de uma nota: a nota com que o ficheiro foi enviado (NULL: ficheiro solto).
    -- A chave estrangeira está depois da tabela comentario (que é criada a seguir).
    comentario_id      BIGINT,
    CONSTRAINT ck_ficheiro_associacao CHECK (num_nonnulls(ordem_trabalho_id, trabalho_id) = 1)
);

CREATE INDEX ix_ficheiro_tipo          ON ficheiro (tipo_ficheiro_id);
CREATE INDEX ix_ficheiro_ordem         ON ficheiro (ordem_trabalho_id);
CREATE INDEX ix_ficheiro_trabalho      ON ficheiro (trabalho_id);
CREATE INDEX ix_ficheiro_carregado_por ON ficheiro (carregado_por);

CREATE TABLE comentario (
    id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ordem_trabalho_id   BIGINT      REFERENCES ordem_trabalho (id),
    trabalho_id         BIGINT      REFERENCES trabalho (id),
    utilizador_id       BIGINT      NOT NULL REFERENCES utilizador (id),
    conteudo            TEXT        NOT NULL,
    data_criacao        TIMESTAMPTZ NOT NULL DEFAULT now(),
    data_edicao         TIMESTAMPTZ,
    eliminado_em        TIMESTAMPTZ,
    -- nota de transição: a etapa concluída quando a nota foi escrita (só em notas de um trabalho)
    etapa_trabalho_id   BIGINT      REFERENCES etapa_trabalho (id),
    CONSTRAINT ck_comentario_associacao CHECK (num_nonnulls(ordem_trabalho_id, trabalho_id) = 1),
    CONSTRAINT ck_comentario_etapa CHECK (etapa_trabalho_id IS NULL OR trabalho_id IS NOT NULL)
);

CREATE INDEX ix_comentario_ordem      ON comentario (ordem_trabalho_id);
CREATE INDEX ix_comentario_trabalho   ON comentario (trabalho_id);
CREATE INDEX ix_comentario_utilizador ON comentario (utilizador_id);
CREATE INDEX ix_comentario_etapa      ON comentario (etapa_trabalho_id);

-- ficheiro.comentario_id: só agora, porque a tabela comentario é criada depois da ficheiro
ALTER TABLE ficheiro ADD CONSTRAINT fk_ficheiro_comentario FOREIGN KEY (comentario_id) REFERENCES comentario (id);
CREATE INDEX ix_ficheiro_comentario ON ficheiro (comentario_id);

-- Notificações dentro do sistema (sininho), não push
CREATE TABLE notificacao (
    id                 BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    utilizador_id      BIGINT       NOT NULL REFERENCES utilizador (id),
    ordem_trabalho_id  BIGINT       REFERENCES ordem_trabalho (id),
    trabalho_id        BIGINT       REFERENCES trabalho (id),
    mensagem           VARCHAR(500) NOT NULL,
    data_criacao       TIMESTAMPTZ  NOT NULL DEFAULT now(),
    data_leitura       TIMESTAMPTZ
);

CREATE INDEX ix_notificacao_ordem    ON notificacao (ordem_trabalho_id);
CREATE INDEX ix_notificacao_trabalho ON notificacao (trabalho_id);
-- contador e lista de notificações por ler de cada utilizador
CREATE INDEX ix_notificacao_por_ler  ON notificacao (utilizador_id, data_criacao DESC)
    WHERE data_leitura IS NULL;

-- ---------------------------------------------------------------------
-- Auditoria
-- ---------------------------------------------------------------------

CREATE TABLE registo_auditoria (
    id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    utilizador_id        BIGINT       REFERENCES utilizador (id),
    acao                 VARCHAR(50)  NOT NULL,
    entidade_afetada     VARCHAR(100) NOT NULL,
    id_entidade_afetada  BIGINT,
    data_hora            TIMESTAMPTZ  NOT NULL DEFAULT now(),
    valores_anteriores   JSONB,
    valores_posteriores  JSONB
);

CREATE INDEX ix_auditoria_utilizador ON registo_auditoria (utilizador_id);
CREATE INDEX ix_auditoria_entidade   ON registo_auditoria (entidade_afetada, id_entidade_afetada);
CREATE INDEX ix_auditoria_data       ON registo_auditoria (data_hora);


-- ---------------------------------------------------------------------
-- Pedidos de alteração dos dados de uma clínica (feitos pela própria clínica).
-- Os dados novos só passam para a tabela cliente quando o Administrador aprova.
-- ---------------------------------------------------------------------

-- Os campos a NULL ficam como estão. O NIF não faz parte do pedido:
-- é a identificação fiscal e só o Administrador o pode alterar.
CREATE TABLE alteracao_cliente (
    id                BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cliente_id        BIGINT       NOT NULL REFERENCES cliente (id),
    pedido_por        BIGINT       NOT NULL REFERENCES utilizador (id),
    -- dados novos pedidos pela clínica
    nome              VARCHAR(150),
    morada_faturacao  VARCHAR(255),
    email             VARCHAR(254),
    telefone          VARCHAR(20),
    -- decisão do Administrador
    estado            VARCHAR(20)  NOT NULL DEFAULT 'pendente',
    data_pedido       TIMESTAMPTZ  NOT NULL DEFAULT now(),
    decidido_por      BIGINT       REFERENCES utilizador (id),
    data_decisao      TIMESTAMPTZ,
    motivo_rejeicao   TEXT,
    CONSTRAINT ck_alteracao_cliente_estado CHECK (estado IN ('pendente', 'aprovado', 'rejeitado')),
    -- um pedido tem de pedir pelo menos uma alteração
    CONSTRAINT ck_alteracao_cliente_dados CHECK (num_nonnulls(nome, morada_faturacao, email, telefone) > 0),
    -- enquanto está pendente não tem decisão; depois de decidido tem quem decidiu e quando
    CONSTRAINT ck_alteracao_cliente_decisao CHECK (
        (estado = 'pendente') = (decidido_por IS NULL)
        AND (decidido_por IS NULL) = (data_decisao IS NULL)
    ),
    CONSTRAINT ck_alteracao_cliente_motivo CHECK (estado <> 'rejeitado' OR motivo_rejeicao IS NOT NULL)
);

CREATE INDEX ix_alteracao_cliente_cliente ON alteracao_cliente (cliente_id);
-- no máximo um pedido à espera de aprovação por clínica
CREATE UNIQUE INDEX uq_alteracao_cliente_pendente ON alteracao_cliente (cliente_id)
    WHERE estado = 'pendente';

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


-- #####################################################################
-- 02_vistas.sql
-- #####################################################################

-- =====================================================================
-- ABD — Lab CD (DentalLab) — 02. Vistas
-- Origem: modelofisico.sql (vw_trabalho_etapa_atual) e pasta crud/ (restantes)
-- Correr depois de 01_tabelas.sql.
-- =====================================================================

-- (origem: modelofisico.sql)
-- Etapa em que cada trabalho se encontra (primeira por concluir)
CREATE OR REPLACE VIEW vw_trabalho_etapa_atual AS
SELECT DISTINCT ON (et.trabalho_id)
       et.trabalho_id,
       et.id AS etapa_trabalho_id,
       et.nome,
       et.ordem,
       et.responsavel_id,
       et.data_inicio
FROM etapa_trabalho et
WHERE et.data_conclusao IS NULL
ORDER BY et.trabalho_id, et.ordem;


-- (origem: crud/crud_cargo_utilizador.sql)
-- cargo

CREATE OR REPLACE VIEW vw_cargo AS
SELECT c.id, c.designacao
FROM cargo c;


-- (origem: crud/crud_cargo_utilizador.sql)
-- utilizador

-- Não mostra o password_hash.
-- cargo_id, cliente_id e ausente estão no fim porque foram acrescentados depois
-- (o CREATE OR REPLACE VIEW só aceita colunas novas no fim).
CREATE OR REPLACE VIEW vw_utilizador AS
SELECT u.id, u.nome, u.email,
       c.designacao AS cargo,
       cl.nome      AS cliente,
       u.password_temporaria, u.ativo,
       u.aprovado_por, u.data_aprovacao, u.criado_em,
       u.cargo_id, u.cliente_id,
       u.ausente
FROM utilizador u
JOIN cargo c         ON c.id = u.cargo_id
LEFT JOIN cliente cl ON cl.id = u.cliente_id;


-- (origem: crud/crud_cliente_etapa_trabalho.sql)
-- cliente

CREATE OR REPLACE VIEW vw_cliente AS
SELECT c.id, c.nome, c.nif, c.morada_faturacao, c.email, c.telefone, c.ativo, c.criado_em,
       -- no fim (acrescentados depois), para o ecrã Clientes do backoffice:
       -- o estado (Suspenso, A aguardar validação ou Ativo) e os trabalhos das ordens por acabar
       CASE
           WHEN NOT c.ativo THEN 'Suspenso'
           WHEN EXISTS (SELECT 1 FROM utilizador u
                        WHERE u.cliente_id = c.id AND u.ativo AND u.data_aprovacao IS NULL)
               THEN 'A aguardar validação'
           ELSE 'Ativo'
       END AS estado,
       (SELECT count(*)
        FROM trabalho t
        JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id
        JOIN estado_ordem e   ON e.id = o.estado_ordem_id
        WHERE o.cliente_id = c.id
          AND o.eliminado_em IS NULL AND t.eliminado_em IS NULL
          AND e.designacao NOT IN ('Concluído', 'Entregue', 'Rejeitado')) AS trabalhos_ativos
FROM cliente c;


-- (origem: crud/crud_cliente_etapa_trabalho.sql)
-- etapa_trabalho

CREATE OR REPLACE VIEW vw_etapa_trabalho AS
SELECT et.id, et.trabalho_id, et.nome, et.ordem,
       u.nome AS responsavel,
       et.data_inicio, et.data_conclusao,
       CASE WHEN et.data_conclusao IS NOT NULL THEN 'Concluída'
            WHEN et.data_inicio IS NOT NULL    THEN 'Em curso'
            ELSE 'Por iniciar'
       END AS estado,
       -- no fim (acrescentados depois): a API confirma quem é o responsável da etapa,
       -- e a ordem (para a mudar para "Em prova" ao concluir)
       et.responsavel_id,
       t.ordem_trabalho_id
FROM etapa_trabalho et
JOIN trabalho t        ON t.id = et.trabalho_id
LEFT JOIN utilizador u ON u.id = et.responsavel_id
WHERE t.eliminado_em IS NULL;


-- (origem: crud/crud_alteracao_cliente.sql)
-- Mostra cada pedido ao lado dos dados atuais da clínica, para o Administrador comparar.
CREATE OR REPLACE VIEW vw_alteracao_cliente AS
SELECT a.id, a.cliente_id,
       up.nome AS pedido_por,
       a.data_pedido,
       -- dados atuais
       c.nome             AS nome_atual,
       c.morada_faturacao AS morada_faturacao_atual,
       c.email            AS email_atual,
       c.telefone         AS telefone_atual,
       -- dados pedidos (NULL = não muda)
       a.nome, a.morada_faturacao, a.email, a.telefone,
       -- decisão
       a.estado,
       ud.nome AS decidido_por,
       a.data_decisao, a.motivo_rejeicao
FROM alteracao_cliente a
JOIN cliente c          ON c.id = a.cliente_id
JOIN utilizador up      ON up.id = a.pedido_por
LEFT JOIN utilizador ud ON ud.id = a.decidido_por;


-- (origem: crud/crud_estado_ordem_ordem_trabalho.sql)
-- estado_ordem

CREATE OR REPLACE VIEW vw_estado_ordem AS
SELECT e.id, e.designacao
FROM estado_ordem e;


-- (origem: crud/crud_tipo_trabalho_trabalho.sql)
-- trabalho

-- Mostra os dentes (trabalho_dente) e a etapa atual (vista vw_trabalho_etapa_atual
-- do modelo físico). Não mostra trabalhos eliminados.
-- A natureza (física ou digital) é a da ordem: todos os trabalhos de uma ordem têm a mesma.
CREATE OR REPLACE VIEW vw_trabalho AS
SELECT t.id, t.ordem_trabalho_id,
       tt.nome AS tipo_trabalho,
       o.natureza, t.cor,
       ARRAY(SELECT d.numero_fdi FROM trabalho_dente d
             WHERE d.trabalho_id = t.id ORDER BY d.numero_fdi) AS dentes,
       ea.nome AS etapa_atual
FROM trabalho t
JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id
JOIN tipo_trabalho tt ON tt.id = t.tipo_trabalho_id
LEFT JOIN vw_trabalho_etapa_atual ea ON ea.trabalho_id = t.id
WHERE t.eliminado_em IS NULL;


-- (origem: crud/crud_estado_ordem_ordem_trabalho.sql)
-- ordem_trabalho

-- Não mostra as ordens eliminadas.
-- No fim (acrescentadas depois), o que o site e a app mostram e assim não têm de calcular:
--   referencia       o número da ordem que se mostra: LCD-<ano>-<número com 4 algarismos>
--   estado_cliente   o estado resumido que a clínica vê: Iniciar, Processamento, Concluído (ou Rejeitado)
--   dias_para_prazo  dias que faltam até ao prazo de entrega (negativo: atrasada), pelo dia de Portugal
--   situacao_prazo   Atrasado, Urgente (até 2 dias), Próximo (até 7 dias) ou No prazo;
--                    NULL quando ainda não tem prazo ou já acabou
--   trabalhos        os trabalhos da ordem, em JSON, sem a etapa de produção (é interna do laboratório)
--   natureza         a encomenda é FISICO ou DIGITAL
CREATE OR REPLACE VIEW vw_ordem_trabalho AS
SELECT o.id,
       c.nome  AS cliente,
       uc.nome AS criado_por,
       ua.nome AS aceite_por,
       e.designacao AS estado,
       o.nome_medico_responsavel, o.nome_paciente, o.sexo_paciente, o.idade_paciente,
       o.data_proxima_consulta, o.observacoes, o.prazo_entrega,
       o.data_criacao, o.data_aceitacao, o.data_inicio, o.data_conclusao, o.data_entrega,
       o.motivo_espera, o.motivo_rejeicao,
       -- ids no fim (acrescentados depois): a API filtra as ordens de cada clínica e pelo estado
       o.cliente_id, o.estado_ordem_id,
       format('LCD-%s-%s', extract(year FROM o.data_criacao AT TIME ZONE 'Europe/Lisbon'),
              lpad(o.id::text, 4, '0')) AS referencia,
       CASE
           WHEN e.designacao IN ('Em avaliação', 'Por iniciar')                  THEN 'Iniciar'
           WHEN e.designacao IN ('Em processamento', 'Em espera', 'Em prova') THEN 'Processamento'
           WHEN e.designacao IN ('Concluído', 'Entregue')                     THEN 'Concluído'
           ELSE e.designacao
       END AS estado_cliente,
       o.prazo_entrega - h.hoje AS dias_para_prazo,
       CASE
           WHEN o.prazo_entrega IS NULL
                OR e.designacao IN ('Concluído', 'Entregue', 'Rejeitado') THEN NULL
           WHEN o.prazo_entrega < h.hoje      THEN 'Atrasado'
           WHEN o.prazo_entrega - h.hoje <= 2 THEN 'Urgente'
           WHEN o.prazo_entrega - h.hoje <= 7 THEN 'Próximo'
           ELSE 'No prazo'
       END AS situacao_prazo,
       (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                   'id', t.id, 'tipo_trabalho', t.tipo_trabalho,
                   'cor', t.cor, 'dentes', t.dentes) ORDER BY t.id), '[]'::jsonb)
        FROM vw_trabalho t
        WHERE t.ordem_trabalho_id = o.id) AS trabalhos,
       o.natureza,
       -- o progresso que a clínica vê: as etapas concluídas e o total, somando todos os trabalhos
       -- da ordem (só os números; as etapas em si são internas do laboratório)
       (SELECT count(*) FILTER (WHERE et.data_conclusao IS NOT NULL)
        FROM etapa_trabalho et
        JOIN trabalho t ON t.id = et.trabalho_id
        WHERE t.ordem_trabalho_id = o.id AND t.eliminado_em IS NULL)::integer AS etapas_concluidas,
       (SELECT count(*)
        FROM etapa_trabalho et
        JOIN trabalho t ON t.id = et.trabalho_id
        WHERE t.ordem_trabalho_id = o.id AND t.eliminado_em IS NULL)::integer AS etapas_total
FROM ordem_trabalho o
JOIN cliente c          ON c.id = o.cliente_id
JOIN utilizador uc      ON uc.id = o.criado_por
LEFT JOIN utilizador ua ON ua.id = o.aceite_por
JOIN estado_ordem e     ON e.id = o.estado_ordem_id
-- o dia de hoje em Portugal (a BD pode estar noutro fuso horário, como no Supabase)
CROSS JOIN (SELECT (now() AT TIME ZONE 'Europe/Lisbon')::date AS hoje) h
WHERE o.eliminado_em IS NULL;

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

-- Um trabalho como o laboratório o vê (GET /trabalhos): o trabalho, os dados da sua ordem,
-- quem tem a etapa atual e todas as etapas, pela ordem, em JSON.
-- ordem_aberta: a ordem ainda não acabou (não está Concluída, Entregue nem Rejeitada).
CREATE OR REPLACE VIEW vw_trabalho_producao AS
SELECT t.id, t.ordem_trabalho_id, t.tipo_trabalho, t.natureza, t.cor, t.dentes, t.etapa_atual,
       o.cliente, o.nome_paciente, o.estado AS estado_ordem, o.prazo_entrega,
       o.cliente_id, o.nome_medico_responsavel, o.sexo_paciente, o.idade_paciente,
       o.data_proxima_consulta, o.observacoes, o.criado_por, o.data_criacao,
       o.referencia, o.dias_para_prazo, o.situacao_prazo,
       o.estado NOT IN ('Concluído', 'Entregue', 'Rejeitado') AS ordem_aberta,
       ea.responsavel_id AS responsavel_atual_id,
       u.nome            AS responsavel_atual,
       (SELECT COALESCE(jsonb_agg(to_jsonb(et) ORDER BY et.ordem), '[]'::jsonb)
        FROM vw_etapa_trabalho et
        WHERE et.trabalho_id = t.id) AS etapas
FROM vw_trabalho t
JOIN vw_ordem_trabalho o             ON o.id = t.ordem_trabalho_id
LEFT JOIN vw_trabalho_etapa_atual ea ON ea.trabalho_id = t.id
LEFT JOIN utilizador u               ON u.id = ea.responsavel_id;


-- (origem: crud/crud_tipo_trabalho_trabalho.sql)
-- tipo_trabalho

CREATE OR REPLACE VIEW vw_tipo_trabalho AS
SELECT t.id, t.nome, t.descricao, t.ativo
FROM tipo_trabalho t;


-- (origem: crud/crud_etapa.sql)
-- etapa (catálogo das etapas de produção)

CREATE OR REPLACE VIEW vw_etapa AS
SELECT e.id, e.nome, e.descricao, e.ativa
FROM etapa e;


-- (origem: crud/crud_etapa_tipo_trabalho.sql)
-- Etapas configuradas para cada tipo de trabalho, pela ordem.

CREATE OR REPLACE VIEW vw_etapa_tipo_trabalho AS
SELECT ett.tipo_trabalho_id, ett.ordem, ett.etapa_id, e.nome
FROM etapa_tipo_trabalho ett
JOIN etapa e ON e.id = ett.etapa_id
ORDER BY ett.tipo_trabalho_id, ett.ordem;

-- ---------------------------------------------------------------------
-- Comunicação: comentários, notificações e ficheiros
-- ---------------------------------------------------------------------

-- comentario
-- Um comentário pertence a uma ordem (a clínica vê-o) ou a um trabalho (nota interna do laboratório).
-- Não mostra os comentários eliminados.
CREATE OR REPLACE VIEW vw_comentario AS
SELECT c.id, c.ordem_trabalho_id, c.trabalho_id,
       c.utilizador_id,
       u.nome      AS autor,
       ca.designacao AS cargo_autor,
       c.conteudo, c.data_criacao, c.data_edicao,
       -- no fim (acrescentado depois): escrito pela clínica (true) ou pelo laboratório (false)
       ca.designacao = 'Cliente' AS da_clinica,
       -- no fim (atualização 14): nota de transição de uma etapa (id e nome da etapa concluída)
       c.etapa_trabalho_id,
       et.nome AS etapa
FROM comentario c
JOIN utilizador u ON u.id = c.utilizador_id
JOIN cargo ca     ON ca.id = u.cargo_id
LEFT JOIN etapa_trabalho et ON et.id = c.etapa_trabalho_id
WHERE c.eliminado_em IS NULL;


-- notificacao
CREATE OR REPLACE VIEW vw_notificacao AS
SELECT n.id, n.utilizador_id, n.ordem_trabalho_id, n.trabalho_id,
       n.mensagem, n.data_criacao, n.data_leitura,
       n.data_leitura IS NOT NULL AS lida
FROM notificacao n;


-- tipo_ficheiro (STL, Fotografia, Documento, Outro)
CREATE OR REPLACE VIEW vw_tipo_ficheiro AS
SELECT t.id, t.designacao
FROM tipo_ficheiro t;


-- ficheiro
-- localizacao é onde o ficheiro está guardado no servidor da API (só a API a usa).
-- Não mostra os ficheiros eliminados.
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


-- ---------------------------------------------------------------------
-- Registo de Atividades (auditoria)
-- ---------------------------------------------------------------------

-- Cada linha de registo_auditoria (preenchida pelo trigger fn_trg_auditoria), com quem fez a alteração
-- e uma descrição em português. As ações mais comuns têm uma descrição própria; as outras ficam com uma
-- descrição geral ("Alterou a clínica n.º 3"). Os valores antes e depois ficam para ver o pormenor.
-- tipo_acao (no fim, acrescentada depois) agrupa as alterações para o filtro "Ação" do site:
-- Criação, Atualização, Eliminação, Estado (a ordem mudou de estado, ou uma etapa começou ou acabou)
-- e Reabertura (uma ordem concluída ou entregue voltou à produção).
CREATE OR REPLACE VIEW vw_registo_auditoria AS
SELECT a.id, a.data_hora, a.utilizador_id,
       u.nome       AS autor,
       c.designacao AS cargo_autor,
       a.acao, a.entidade_afetada, a.id_entidade_afetada,
       CASE
           -- ordens: criada, e cada mudança de estado
           WHEN a.entidade_afetada = 'ordem_trabalho' AND a.acao = 'INSERT'
               THEN format('Criou a ordem n.º %s', a.id_entidade_afetada)
           WHEN a.entidade_afetada = 'ordem_trabalho' AND a.acao = 'UPDATE'
                AND ea.id IS DISTINCT FROM ep.id
               THEN format('A ordem n.º %s passou de "%s" para "%s"', a.id_entidade_afetada, ea.designacao, ep.designacao)

           -- etapas de produção: concluída, começada, atribuída
           WHEN a.entidade_afetada = 'etapa_trabalho' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'data_conclusao' IS NULL
                AND a.valores_posteriores ->> 'data_conclusao' IS NOT NULL
               THEN format('Concluiu a etapa "%s" do trabalho n.º %s',
                           a.valores_posteriores ->> 'nome', a.valores_posteriores ->> 'trabalho_id')
           WHEN a.entidade_afetada = 'etapa_trabalho' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'data_inicio' IS NULL
                AND a.valores_posteriores ->> 'data_inicio' IS NOT NULL
               THEN format('Começou a etapa "%s" do trabalho n.º %s',
                           a.valores_posteriores ->> 'nome', a.valores_posteriores ->> 'trabalho_id')
           WHEN a.entidade_afetada = 'etapa_trabalho' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'responsavel_id' IS DISTINCT FROM a.valores_posteriores ->> 'responsavel_id'
               THEN format('Atribuiu a etapa "%s" do trabalho n.º %s a %s',
                           a.valores_posteriores ->> 'nome', a.valores_posteriores ->> 'trabalho_id', ur.nome)

           -- contas
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'INSERT'
               THEN format('Criou a conta de %s', a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'UPDATE'
                AND a.valores_posteriores ? 'password_alterada'
               THEN format('Mudou a palavra-passe de %s', a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'data_aprovacao' IS NULL
                AND a.valores_posteriores ->> 'data_aprovacao' IS NOT NULL
               THEN format('Aprovou a conta de %s', a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'ativo' <> a.valores_posteriores ->> 'ativo'
               THEN format('%s a conta de %s',
                           CASE WHEN (a.valores_posteriores ->> 'ativo')::boolean THEN 'Reativou' ELSE 'Desativou' END,
                           a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'utilizador' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'ausente' <> a.valores_posteriores ->> 'ausente'
               THEN format('Marcou %s como %s', a.valores_posteriores ->> 'nome',
                           CASE WHEN (a.valores_posteriores ->> 'ausente')::boolean THEN 'ausente' ELSE 'disponível' END)

           -- clínicas
           WHEN a.entidade_afetada = 'cliente' AND a.acao = 'INSERT'
               THEN format('Criou a clínica %s', a.valores_posteriores ->> 'nome')
           WHEN a.entidade_afetada = 'cliente' AND a.acao = 'UPDATE'
                AND a.valores_anteriores ->> 'ativo' <> a.valores_posteriores ->> 'ativo'
               THEN format('%s a clínica %s',
                           CASE WHEN (a.valores_posteriores ->> 'ativo')::boolean THEN 'Reativou' ELSE 'Suspendeu' END,
                           a.valores_posteriores ->> 'nome')

           -- ficheiros
           WHEN a.entidade_afetada = 'ficheiro' AND a.acao = 'INSERT'
               THEN format('Enviou o ficheiro "%s"', a.valores_posteriores ->> 'nome')

           -- os dados do laboratório (há um só registo, criado na instalação)
           WHEN a.entidade_afetada = 'laboratorio'
               THEN CASE a.acao WHEN 'INSERT' THEN 'Criou os dados do laboratório'
                                ELSE 'Alterou os dados do laboratório' END

           -- as outras alterações: descrição geral
           ELSE format('%s %s n.º %s',
                       CASE a.acao WHEN 'INSERT' THEN 'Criou' WHEN 'UPDATE' THEN 'Alterou' ELSE 'Apagou' END,
                       CASE a.entidade_afetada
                           WHEN 'ordem_trabalho'    THEN 'a ordem'
                           WHEN 'trabalho'          THEN 'o trabalho'
                           WHEN 'etapa_trabalho'    THEN 'a etapa'
                           WHEN 'cliente'           THEN 'a clínica'
                           WHEN 'utilizador'        THEN 'a conta'
                           WHEN 'cargo'             THEN 'o cargo'
                           WHEN 'tipo_trabalho'     THEN 'o tipo de trabalho'
                           WHEN 'estado_ordem'      THEN 'o estado'
                           WHEN 'alteracao_cliente' THEN 'o pedido de alteração'
                           WHEN 'ficheiro'          THEN 'o ficheiro'
                           ELSE a.entidade_afetada
                       END,
                       a.id_entidade_afetada)
       END AS descricao,
       a.valores_anteriores, a.valores_posteriores,
       CASE
           WHEN a.entidade_afetada = 'ordem_trabalho' AND a.acao = 'UPDATE'
                AND ea.designacao IN ('Concluído', 'Entregue')
                AND ep.designacao NOT IN ('Concluído', 'Entregue', 'Rejeitado')
               THEN 'Reabertura'
           WHEN a.entidade_afetada = 'ordem_trabalho' AND a.acao = 'UPDATE'
                AND ea.id IS DISTINCT FROM ep.id
               THEN 'Estado'
           WHEN a.entidade_afetada = 'etapa_trabalho' AND a.acao = 'UPDATE'
                AND (a.valores_anteriores ->> 'data_inicio' IS DISTINCT FROM a.valores_posteriores ->> 'data_inicio'
                     OR a.valores_anteriores ->> 'data_conclusao' IS DISTINCT FROM a.valores_posteriores ->> 'data_conclusao')
               THEN 'Estado'
           WHEN a.acao = 'INSERT' THEN 'Criação'
           WHEN a.acao = 'DELETE' THEN 'Eliminação'
           ELSE 'Atualização'
       END AS tipo_acao
FROM registo_auditoria a
LEFT JOIN utilizador u    ON u.id = a.utilizador_id
LEFT JOIN cargo c         ON c.id = u.cargo_id
-- estados da ordem antes e depois (para "passou de ... para ...")
LEFT JOIN estado_ordem ea ON ea.id = (a.valores_anteriores ->> 'estado_ordem_id')::bigint
LEFT JOIN estado_ordem ep ON ep.id = (a.valores_posteriores ->> 'estado_ordem_id')::bigint
-- responsável de uma etapa (para "atribuiu ... a ...")
LEFT JOIN utilizador ur   ON ur.id = (a.valores_posteriores ->> 'responsavel_id')::bigint;



-- Carga de trabalho e disponibilidade de cada colaborador ativo do laboratório
-- (exclui clientes e contas inativas). Mostra etapas em curso, trabalhos distintos
-- com etapas por concluir, etapas concluídas no mês atual (hora de Portugal) e o
-- estado ("Ausente", "Ocupado" ou "Disponível").
CREATE OR REPLACE VIEW vw_carga_colaborador AS
SELECT
    u.id AS colaborador_id,
    u.nome,
    c.designacao AS cargo,
    COALESCE(et_agg.etapas_em_curso, 0) AS etapas_em_curso,
    COALESCE(et_agg.trabalhos_por_acabar, 0) AS trabalhos_por_acabar,
    COALESCE(et_agg.etapas_concluidas_mes, 0) AS etapas_concluidas_mes,
    CASE
        WHEN COALESCE(u.ausente, false) THEN 'Ausente'
        WHEN COALESCE(et_agg.etapas_em_curso, 0) > 0 THEN 'Ocupado'
        ELSE 'Disponível'
    END AS estado
FROM utilizador u
LEFT JOIN cargo c
    ON c.id = u.cargo_id
LEFT JOIN LATERAL (
    SELECT
        COUNT(*) FILTER (
            WHERE et.data_inicio IS NOT NULL
              AND et.data_conclusao IS NULL
        )::integer AS etapas_em_curso,
        COUNT(DISTINCT et.trabalho_id) FILTER (
            WHERE et.data_conclusao IS NULL
              AND t.eliminado_em IS NULL
        )::integer AS trabalhos_por_acabar,
        COUNT(*) FILTER (
            WHERE et.data_conclusao IS NOT NULL
              AND (et.data_conclusao AT TIME ZONE 'Europe/Lisbon') >= date_trunc('month', now() AT TIME ZONE 'Europe/Lisbon')
              AND (et.data_conclusao AT TIME ZONE 'Europe/Lisbon') < (date_trunc('month', now() AT TIME ZONE 'Europe/Lisbon') + interval '1 month')
        )::integer AS etapas_concluidas_mes
    FROM etapa_trabalho et
    LEFT JOIN trabalho t
        ON t.id = et.trabalho_id
    WHERE et.responsavel_id = u.id
) et_agg ON true
WHERE COALESCE(u.ativo, true) = true
  AND u.cliente_id IS NULL
ORDER BY u.nome;


-- Dados do laboratório (uma só linha)
CREATE OR REPLACE VIEW vw_laboratorio AS
SELECT id, nome, nif, morada, telefone, email, apresentacao
FROM laboratorio;


-- #####################################################################
-- 03_funcoes.sql
-- #####################################################################

-- =====================================================================
-- ABD — Lab CD (DentalLab) — 03. Funções (PL/pgSQL)
-- Origem: pasta crud/ do DentalLab.
-- Cada entidade tem uma função fn_<entidade>_crud(p_operacao, p_id, ...)
-- que faz CREATE, UPDATE e DELETE e devolve o id do registo afetado.
-- Correr depois de 02_vistas.sql.
--
-- Erros (RAISE EXCEPTION): a mensagem é em português e chega assim ao utilizador.
-- Alguns casos levam também um código, para a API responder com o código HTTP certo:
--   * o registo a alterar, apagar ou usar como "pai" não existe:
--       USING ERRCODE = 'no_data_found'     (a API responde 404)
--   * já existe um registo com esse valor (designação, email, NIF...):
--       USING ERRCODE = 'unique_violation'  (a API responde 409)
--   * o registo não está no estado certo para isto (ex.: conta já aprovada, etapa já iniciada):
--       USING ERRCODE = 'object_not_in_prerequisite_state'  (a API responde 409)
--   * o registo ainda está a ser usado (ex.: cargo com utilizadores):
--       USING ERRCODE = 'object_in_use'  (a API responde 409)
-- Os outros erros ficam sem código (a API responde 400). Um id de outra tabela que vem
-- nos dados (ex.: o cliente de uma ordem nova) também fica sem código: é um dado inválido.
-- =====================================================================

-- (origem: crud/crud_cargo_utilizador.sql)
-- CREATE, UPDATE e DELETE; devolve o id do registo afetado.
-- Em UPDATE, os parâmetros a NULL mantêm o valor atual.
CREATE OR REPLACE FUNCTION public.fn_cargo_crud(
    p_operacao   character varying,
    p_id         bigint,
    p_designacao character varying DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    n          integer;
BEGIN
    IF v_operacao IN ('UPDATE', 'DELETE') THEN
        SELECT count(*) INTO n FROM cargo WHERE id = p_id;
        IF n = 0 THEN
            RAISE EXCEPTION 'O cargo % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
    END IF;

    IF v_operacao = 'CREATE' THEN
        IF p_designacao IS NULL OR trim(p_designacao) = '' THEN
            RAISE EXCEPTION 'Tem de indicar a designação do cargo';
        END IF;

        SELECT count(*) INTO n FROM cargo WHERE designacao = p_designacao;
        IF n > 0 THEN
            RAISE EXCEPTION 'Já existe o cargo %', p_designacao
                USING ERRCODE = 'unique_violation';
        END IF;

        INSERT INTO cargo(designacao) VALUES (p_designacao)
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE cargo
        SET designacao = COALESCE(p_designacao, designacao)
        WHERE id = p_id;
        v_id := p_id;

    ELSIF v_operacao = 'DELETE' THEN
        -- a tabela não tem ativo nem eliminado_em: só se apaga se não estiver em uso
        SELECT count(*) INTO n FROM utilizador WHERE cargo_id = p_id;
        IF n > 0 THEN
            RAISE EXCEPTION 'O cargo % tem utilizadores associados', p_id
                USING ERRCODE = 'object_in_use';
        END IF;

        DELETE FROM cargo WHERE id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    RETURN v_id;
END;
$BODY$;


-- (origem: crud/crud_cargo_utilizador.sql)
-- A password chega já em hash (gerado pela aplicação), nunca em texto simples.
-- p_aprovado_por aprova a conta. DELETE desativa a conta (ativo = FALSE);
-- UPDATE com p_ativo = TRUE reativa-a. p_ausente marca uma pessoa do laboratório
-- como ausente (TRUE) ou de volta (FALSE).
CREATE OR REPLACE FUNCTION public.fn_utilizador_crud(
    p_operacao            character varying,
    p_id                  bigint,
    p_cargo_id            bigint            DEFAULT NULL,
    p_cliente_id          bigint            DEFAULT NULL,
    p_nome                character varying DEFAULT NULL,
    p_email               character varying DEFAULT NULL,
    p_password_hash       character varying DEFAULT NULL,
    p_password_temporaria boolean           DEFAULT NULL,
    p_ativo               boolean           DEFAULT NULL,
    p_aprovado_por        bigint            DEFAULT NULL,
    p_ausente             boolean           DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    v_cargo    character varying;
    v_cliente  bigint;
    n          integer;
BEGIN
    IF v_operacao IN ('UPDATE', 'DELETE') THEN
        SELECT count(*) INTO n FROM utilizador WHERE id = p_id;
        IF n = 0 THEN
            RAISE EXCEPTION 'O utilizador % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
    END IF;

    IF v_operacao IN ('CREATE', 'UPDATE') THEN
        IF p_email IS NOT NULL THEN
            SELECT count(*) INTO n FROM utilizador
            WHERE lower(email) = lower(p_email) AND id IS DISTINCT FROM p_id;
            IF n > 0 THEN
                RAISE EXCEPTION 'Já existe um utilizador com o email %', p_email
                    USING ERRCODE = 'unique_violation';
            END IF;
        END IF;

        IF p_aprovado_por IS NOT NULL THEN
            SELECT count(*) INTO n
            FROM utilizador u
            JOIN cargo c ON c.id = u.cargo_id
            WHERE u.id = p_aprovado_por AND c.designacao = 'Administrador' AND u.ativo;
            IF n = 0 THEN
                RAISE EXCEPTION 'A conta só pode ser aprovada por um administrador ativo';
            END IF;
        END IF;
    END IF;

    IF v_operacao = 'CREATE' THEN
        IF p_cargo_id IS NULL OR p_nome IS NULL OR p_email IS NULL OR p_password_hash IS NULL THEN
            RAISE EXCEPTION 'Tem de indicar o cargo, o nome, o email e a password';
        END IF;

        -- contas aprovadas na criação ficam logo ativas; as restantes ficam pendentes
        INSERT INTO utilizador(cargo_id, cliente_id, nome, email, password_hash,
                               password_temporaria, aprovado_por, data_aprovacao)
        VALUES (p_cargo_id, p_cliente_id, p_nome, p_email, p_password_hash,
                COALESCE(p_password_temporaria, FALSE), p_aprovado_por,
                CASE WHEN p_aprovado_por IS NOT NULL THEN now() END)
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE utilizador
        SET cargo_id            = COALESCE(p_cargo_id, cargo_id),
            cliente_id          = COALESCE(p_cliente_id, cliente_id),
            nome                = COALESCE(p_nome, nome),
            email               = COALESCE(p_email, email),
            password_hash       = COALESCE(p_password_hash, password_hash),
            password_temporaria = COALESCE(p_password_temporaria, password_temporaria),
            ativo               = COALESCE(p_ativo, ativo),
            ausente             = COALESCE(p_ausente, ausente),
            aprovado_por        = COALESCE(p_aprovado_por, aprovado_por),
            data_aprovacao      = CASE WHEN p_aprovado_por IS NOT NULL THEN now()
                                       ELSE data_aprovacao END
        WHERE id = p_id;
        v_id := p_id;

    ELSIF v_operacao = 'DELETE' THEN
        UPDATE utilizador SET ativo = FALSE WHERE id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    -- Administrador e Colaborador são internos; só o cargo Cliente tem cliente associado.
    -- Se a regra falhar, a exceção desfaz a operação.
    IF v_operacao IN ('CREATE', 'UPDATE') THEN
        SELECT c.designacao, u.cliente_id INTO v_cargo, v_cliente
        FROM utilizador u
        JOIN cargo c ON c.id = u.cargo_id
        WHERE u.id = v_id;

        IF v_cargo = 'Cliente' AND v_cliente IS NULL THEN
            RAISE EXCEPTION 'Um utilizador com o cargo Cliente tem de ter um cliente associado';
        ELSIF v_cargo <> 'Cliente' AND v_cliente IS NOT NULL THEN
            RAISE EXCEPTION 'Só os utilizadores com o cargo Cliente podem ter cliente associado';
        END IF;

        IF v_cargo = 'Cliente' AND p_ausente THEN
            RAISE EXCEPTION 'Só as pessoas do laboratório podem ficar ausentes';
        END IF;
    END IF;

    RETURN v_id;
END;
$BODY$;


-- (origem: crud/crud_cargo_utilizador.sql)
-- login

-- Devolve os dados de que a API precisa para o login, incluindo o password_hash.
-- É a única forma de ler o password_hash (a vw_utilizador esconde-o de propósito).
-- O email não distingue maiúsculas de minúsculas. Se não existir, não devolve nenhuma linha.
-- A API compara a palavra-passe com o hash e depois decide pelo "ativo" e pelo "aprovado".
CREATE OR REPLACE FUNCTION public.fn_utilizador_login(
    p_email character varying)
RETURNS TABLE (
    id                  bigint,
    nome                character varying,
    email               character varying,
    cargo               character varying,
    cliente_id          bigint,
    password_hash       character varying,
    password_temporaria boolean,
    ativo               boolean,
    aprovado            boolean)
LANGUAGE 'sql'
AS $BODY$
    SELECT u.id, u.nome, u.email,
           c.designacao,
           u.cliente_id, u.password_hash, u.password_temporaria, u.ativo,
           u.data_aprovacao IS NOT NULL
    FROM utilizador u
    JOIN cargo c ON c.id = u.cargo_id
    WHERE lower(u.email) = lower(p_email);
$BODY$;


-- O password_hash de uma conta ativa, pelo id (para mudar ou recuperar a palavra-passe,
-- quando já se sabe quem é). Se a conta não existir ou estiver desativada, devolve NULL.
CREATE OR REPLACE FUNCTION public.fn_utilizador_password_hash(
    p_utilizador_id bigint)
RETURNS character varying
LANGUAGE 'sql'
AS $BODY$
    SELECT password_hash FROM utilizador WHERE id = p_utilizador_id AND ativo;
$BODY$;


-- (origem: crud/crud_cargo_utilizador.sql)
-- registo de clínica

-- Registo feito pela própria clínica, na página pública de registo.
-- Cria o cliente e a conta de acesso (cargo Cliente) de uma só vez:
-- se uma das partes falhar (ex.: email já usado), não fica nada criado.
-- A conta usa o mesmo nome e email da clínica e fica por aprovar até o Administrador a aprovar.
-- A password chega já em hash (gerado pela API). Devolve o id do cliente criado.
CREATE OR REPLACE FUNCTION public.fn_registar_clinica(
    p_nome             character varying,
    p_nif              character varying,
    p_morada_faturacao character varying,
    p_telefone         character varying,
    p_email            character varying,
    p_password_hash    character varying)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_cargo_id   bigint;
    v_cliente_id bigint;
BEGIN
    IF p_email IS NULL OR trim(p_email) = '' THEN
        RAISE EXCEPTION 'Tem de indicar o email';
    END IF;

    SELECT id INTO v_cargo_id FROM cargo WHERE designacao = 'Cliente';

    -- as validações (nome, NIF repetido, email repetido...) são as das funções CRUD
    v_cliente_id := fn_cliente_crud(
        p_operacao         => 'CREATE',
        p_id               => NULL,
        p_nome             => p_nome,
        p_nif              => p_nif,
        p_morada_faturacao => p_morada_faturacao,
        p_email            => p_email,
        p_telefone         => p_telefone);

    -- sem p_aprovado_por: a conta fica por aprovar
    PERFORM fn_utilizador_crud(
        p_operacao      => 'CREATE',
        p_id            => NULL,
        p_cargo_id      => v_cargo_id,
        p_cliente_id    => v_cliente_id,
        p_nome          => p_nome,
        p_email         => p_email,
        p_password_hash => p_password_hash);

    RETURN v_cliente_id;
END;
$BODY$;


-- (origem: crud/crud_cargo_utilizador.sql)
-- aprovação de contas

-- O Administrador aprova uma conta que está à espera (ex.: uma clínica que se registou sozinha).
-- Só aprova contas ativas e ainda por aprovar. Devolve o id do utilizador.
-- Quem aprova tem de ser um administrador ativo (verificado pela fn_utilizador_crud).
-- Para recusar um registo, desativa-se a conta (fn_utilizador_crud com DELETE).
CREATE OR REPLACE FUNCTION public.fn_aprovar_utilizador(
    p_id           bigint,
    p_aprovado_por bigint)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_conta utilizador%ROWTYPE;
BEGIN
    -- Bloqueia a conta até ao fim da transação (dois administradores a aprovar ao mesmo tempo:
    -- o segundo espera e depois vê-a aprovada)
    SELECT * INTO v_conta FROM utilizador WHERE id = p_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'O utilizador % não existe', p_id
            USING ERRCODE = 'no_data_found';
    END IF;
    IF v_conta.data_aprovacao IS NOT NULL THEN
        RAISE EXCEPTION 'Esta conta já está aprovada'
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
    IF NOT v_conta.ativo THEN
        RAISE EXCEPTION 'Esta conta está desativada; reative-a antes de a aprovar'
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    RETURN fn_utilizador_crud(p_operacao => 'UPDATE', p_id => p_id, p_aprovado_por => p_aprovado_por);
END;
$BODY$;


-- (origem: crud/crud_cliente_etapa_trabalho.sql)
-- CREATE, UPDATE e DELETE; devolve o id do registo afetado.
-- Em UPDATE, os parâmetros a NULL mantêm o valor atual.
-- DELETE desativa o cliente (ativo = FALSE); UPDATE com p_ativo = TRUE reativa-o.
-- As contas de acesso da clínica (utilizadores com este cliente_id) são desativadas
-- e reativadas ao mesmo tempo que a clínica.
CREATE OR REPLACE FUNCTION public.fn_cliente_crud(
    p_operacao         character varying,
    p_id               bigint,
    p_nome             character varying DEFAULT NULL,
    p_nif              character varying DEFAULT NULL,
    p_morada_faturacao character varying DEFAULT NULL,
    p_email            character varying DEFAULT NULL,
    p_telefone         character varying DEFAULT NULL,
    p_ativo            boolean           DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    n          integer;
BEGIN
    IF v_operacao IN ('UPDATE', 'DELETE') THEN
        SELECT count(*) INTO n FROM cliente WHERE id = p_id;
        IF n = 0 THEN
            RAISE EXCEPTION 'O cliente % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
    END IF;

    IF v_operacao IN ('CREATE', 'UPDATE') AND p_nif IS NOT NULL THEN
        IF length(p_nif) <> 9 THEN
            RAISE EXCEPTION 'O NIF tem de ter 9 dígitos';
        END IF;

        SELECT count(*) INTO n FROM cliente WHERE nif = p_nif AND id IS DISTINCT FROM p_id;
        IF n > 0 THEN
            RAISE EXCEPTION 'Já existe um cliente com o NIF %', p_nif
                USING ERRCODE = 'unique_violation';
        END IF;
    END IF;

    IF v_operacao = 'CREATE' THEN
        IF p_nome IS NULL OR p_nif IS NULL THEN
            RAISE EXCEPTION 'Tem de indicar o nome e o NIF do cliente';
        END IF;

        INSERT INTO cliente(nome, nif, morada_faturacao, email, telefone)
        VALUES (p_nome, p_nif, p_morada_faturacao, p_email, p_telefone)
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE cliente
        SET nome             = COALESCE(p_nome, nome),
            nif              = COALESCE(p_nif, nif),
            morada_faturacao = COALESCE(p_morada_faturacao, morada_faturacao),
            email            = COALESCE(p_email, email),
            telefone         = COALESCE(p_telefone, telefone),
            ativo            = COALESCE(p_ativo, ativo)
        WHERE id = p_id;
        -- ao desativar ou reativar a clínica, as contas de acesso dela acompanham
        IF p_ativo IS NOT NULL THEN
            UPDATE utilizador SET ativo = p_ativo WHERE cliente_id = p_id;
        END IF;
        v_id := p_id;

    ELSIF v_operacao = 'DELETE' THEN
        -- o cliente mantém-se por causa do histórico de ordens
        UPDATE cliente SET ativo = FALSE WHERE id = p_id;
        -- as contas de acesso da clínica deixam de poder entrar
        UPDATE utilizador SET ativo = FALSE WHERE cliente_id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    RETURN v_id;
END;
$BODY$;


-- (origem: crud/crud_cliente_etapa_trabalho.sql)
-- No CREATE, sem p_nome usa o nome da etapa do catálogo (p_etapa_id) e,
-- sem p_ordem, coloca a etapa a seguir à última do trabalho.
-- A tabela não tem eliminação lógica: DELETE apaga a etapa, mas só se ainda
-- não tiver sido iniciada.
-- O responsável tem de ser do laboratório, ter a conta ativa e não estar ausente
-- (quem está ausente não assume etapas nem lhe atribuem etapas).
CREATE OR REPLACE FUNCTION public.fn_etapa_trabalho_crud(
    p_operacao       character varying,
    p_id             bigint,
    p_trabalho_id    bigint            DEFAULT NULL,
    p_etapa_id       bigint            DEFAULT NULL,
    p_nome           character varying DEFAULT NULL,
    p_ordem          smallint          DEFAULT NULL,
    p_responsavel_id bigint            DEFAULT NULL,
    p_data_inicio    timestamptz       DEFAULT NULL,
    p_data_conclusao timestamptz       DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    v_nome     character varying;
    v_ordem    smallint;
    v_inicio   timestamptz;
    v_fim      timestamptz;
    v_nome_ausente character varying;
    n          integer;
BEGIN
    IF v_operacao IN ('UPDATE', 'DELETE') THEN
        SELECT count(*) INTO n FROM etapa_trabalho WHERE id = p_id;
        IF n = 0 THEN
            RAISE EXCEPTION 'A etapa de trabalho % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
    END IF;

    IF v_operacao IN ('CREATE', 'UPDATE') AND p_responsavel_id IS NOT NULL THEN
        SELECT count(*) INTO n FROM utilizador
        WHERE id = p_responsavel_id AND ativo AND cliente_id IS NULL;
        IF n = 0 THEN
            RAISE EXCEPTION 'O responsável tem de ser um utilizador ativo do laboratório';
        END IF;

        -- o nome do responsável, só se estiver ausente
        SELECT nome INTO v_nome_ausente FROM utilizador
        WHERE id = p_responsavel_id AND ausente;
        IF v_nome_ausente IS NOT NULL THEN
            RAISE EXCEPTION '% está ausente e não pode receber etapas novas', v_nome_ausente
                USING ERRCODE = 'object_not_in_prerequisite_state';
        END IF;
    END IF;

    IF v_operacao = 'CREATE' THEN
        SELECT count(*) INTO n FROM trabalho WHERE id = p_trabalho_id AND eliminado_em IS NULL;
        IF n = 0 THEN
            RAISE EXCEPTION 'O trabalho % não existe', p_trabalho_id
                USING ERRCODE = 'no_data_found';
        END IF;

        v_nome := p_nome;
        IF v_nome IS NULL AND p_etapa_id IS NOT NULL THEN
            SELECT nome INTO v_nome FROM etapa WHERE id = p_etapa_id;
        END IF;
        IF v_nome IS NULL THEN
            RAISE EXCEPTION 'Tem de indicar o nome da etapa ou uma etapa do catálogo';
        END IF;

        v_ordem := p_ordem;
        IF v_ordem IS NULL THEN
            SELECT COALESCE(max(ordem), 0) + 1 INTO v_ordem
            FROM etapa_trabalho WHERE trabalho_id = p_trabalho_id;
        END IF;

        INSERT INTO etapa_trabalho(trabalho_id, etapa_id, nome, ordem, responsavel_id,
                                   data_inicio, data_conclusao)
        VALUES (p_trabalho_id, p_etapa_id, v_nome, v_ordem, p_responsavel_id,
                p_data_inicio, p_data_conclusao)
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE etapa_trabalho
        SET etapa_id       = COALESCE(p_etapa_id, etapa_id),
            nome           = COALESCE(p_nome, nome),
            ordem          = COALESCE(p_ordem, ordem),
            responsavel_id = COALESCE(p_responsavel_id, responsavel_id),
            data_inicio    = COALESCE(p_data_inicio, data_inicio),
            data_conclusao = COALESCE(p_data_conclusao, data_conclusao)
        WHERE id = p_id;
        v_id := p_id;

    ELSIF v_operacao = 'DELETE' THEN
        SELECT data_inicio INTO v_inicio FROM etapa_trabalho WHERE id = p_id;
        IF v_inicio IS NOT NULL THEN
            RAISE EXCEPTION 'Só é possível eliminar etapas que ainda não foram iniciadas'
                USING ERRCODE = 'object_not_in_prerequisite_state';
        END IF;

        DELETE FROM etapa_trabalho WHERE id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    -- as regras de responsável e de início/conclusão são garantidas pelas
    -- restrições CHECK da tabela; falta a ordem das datas
    IF v_operacao IN ('CREATE', 'UPDATE') THEN
        SELECT data_inicio, data_conclusao INTO v_inicio, v_fim
        FROM etapa_trabalho WHERE id = v_id;
        IF v_fim < v_inicio THEN
            RAISE EXCEPTION 'A data de conclusão não pode ser anterior à data de início';
        END IF;
    END IF;

    RETURN v_id;
END;
$BODY$;


-- (origem: crud/crud_alteracao_cliente.sql)
-- A clínica pede para alterar os seus dados. Devolve o id do pedido.
-- Os parâmetros a NULL (ou vazios) ficam como estão.
CREATE OR REPLACE FUNCTION public.fn_pedir_alteracao_cliente(
    p_cliente_id       bigint,
    p_pedido_por       bigint,
    p_nome             character varying DEFAULT NULL,
    p_morada_faturacao character varying DEFAULT NULL,
    p_email            character varying DEFAULT NULL,
    p_telefone         character varying DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_nome     character varying := NULLIF(trim(p_nome), '');
    v_morada   character varying := NULLIF(trim(p_morada_faturacao), '');
    v_email    character varying := NULLIF(trim(p_email), '');
    v_telefone character varying := NULLIF(trim(p_telefone), '');
    v_id       bigint;
    n          integer;
BEGIN
    SELECT count(*) INTO n FROM cliente WHERE id = p_cliente_id AND ativo;
    IF n = 0 THEN
        RAISE EXCEPTION 'O cliente % não existe ou está inativo', p_cliente_id;
    END IF;

    -- só uma conta da própria clínica pode pedir alterações aos dados dela
    SELECT count(*) INTO n FROM utilizador
    WHERE id = p_pedido_por AND cliente_id = p_cliente_id AND ativo;
    IF n = 0 THEN
        RAISE EXCEPTION 'Só a própria clínica pode pedir alterações aos seus dados';
    END IF;

    IF v_nome IS NULL AND v_morada IS NULL AND v_email IS NULL AND v_telefone IS NULL THEN
        RAISE EXCEPTION 'Indique pelo menos um dado a alterar';
    END IF;

    SELECT count(*) INTO n FROM alteracao_cliente
    WHERE cliente_id = p_cliente_id AND estado = 'pendente';
    IF n > 0 THEN
        RAISE EXCEPTION 'Já existe um pedido de alteração à espera de aprovação'
            USING ERRCODE = 'unique_violation';
    END IF;

    INSERT INTO alteracao_cliente(cliente_id, pedido_por, nome, morada_faturacao, email, telefone)
    VALUES (p_cliente_id, p_pedido_por, v_nome, v_morada, v_email, v_telefone)
    RETURNING id INTO v_id;

    RETURN v_id;
END;
$BODY$;


-- (origem: crud/crud_alteracao_cliente.sql)
-- O Administrador aprova (p_aprovar = TRUE) ou rejeita (FALSE) um pedido. Devolve o id do pedido.
-- Ao aprovar, os dados novos passam para a tabela cliente através da fn_cliente_crud
-- (assim valem as mesmas validações). Ao rejeitar, o motivo é obrigatório.
CREATE OR REPLACE FUNCTION public.fn_decidir_alteracao_cliente(
    p_id              bigint,
    p_decidido_por    bigint,
    p_aprovar         boolean,
    p_motivo_rejeicao text DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_pedido alteracao_cliente%ROWTYPE;
    n        integer;
BEGIN
    -- Bloqueia o pedido até ao fim da transação (aprovar e rejeitar ao mesmo tempo:
    -- o segundo espera e depois vê-o decidido)
    SELECT * INTO v_pedido FROM alteracao_cliente WHERE id = p_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'O pedido de alteração % não existe', p_id
            USING ERRCODE = 'no_data_found';
    END IF;
    IF v_pedido.estado <> 'pendente' THEN
        RAISE EXCEPTION 'O pedido de alteração % já foi decidido', p_id
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    SELECT count(*) INTO n
    FROM utilizador u
    JOIN cargo c ON c.id = u.cargo_id
    WHERE u.id = p_decidido_por AND c.designacao = 'Administrador' AND u.ativo;
    IF n = 0 THEN
        RAISE EXCEPTION 'Só um administrador ativo pode decidir pedidos de alteração';
    END IF;

    IF p_aprovar IS NULL THEN
        RAISE EXCEPTION 'Indique se o pedido é aprovado ou rejeitado';

    ELSIF p_aprovar THEN
        -- os campos a NULL ficam como estão (COALESCE da fn_cliente_crud); o NIF não muda
        PERFORM fn_cliente_crud(
            p_operacao         => 'UPDATE',
            p_id               => v_pedido.cliente_id,
            p_nome             => v_pedido.nome,
            p_morada_faturacao => v_pedido.morada_faturacao,
            p_email            => v_pedido.email,
            p_telefone         => v_pedido.telefone);

        UPDATE alteracao_cliente
        SET estado = 'aprovado', decidido_por = p_decidido_por, data_decisao = now()
        WHERE id = p_id;

    ELSE
        IF p_motivo_rejeicao IS NULL OR trim(p_motivo_rejeicao) = '' THEN
            RAISE EXCEPTION 'Tem de indicar o motivo da rejeição';
        END IF;

        UPDATE alteracao_cliente
        SET estado = 'rejeitado', decidido_por = p_decidido_por, data_decisao = now(),
            motivo_rejeicao = p_motivo_rejeicao
        WHERE id = p_id;
    END IF;

    RETURN p_id;
END;
$BODY$;


-- (origem: crud/crud_estado_ordem_ordem_trabalho.sql)
-- CREATE, UPDATE e DELETE; devolve o id do registo afetado.
-- Em UPDATE, os parâmetros a NULL mantêm o valor atual.
CREATE OR REPLACE FUNCTION public.fn_estado_ordem_crud(
    p_operacao   character varying,
    p_id         bigint,
    p_designacao character varying DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    n          integer;
BEGIN
    IF v_operacao IN ('UPDATE', 'DELETE') THEN
        SELECT count(*) INTO n FROM estado_ordem WHERE id = p_id;
        IF n = 0 THEN
            RAISE EXCEPTION 'O estado % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
    END IF;

    IF v_operacao = 'CREATE' THEN
        IF p_designacao IS NULL OR trim(p_designacao) = '' THEN
            RAISE EXCEPTION 'Tem de indicar a designação do estado';
        END IF;

        SELECT count(*) INTO n FROM estado_ordem WHERE designacao = p_designacao;
        IF n > 0 THEN
            RAISE EXCEPTION 'Já existe o estado %', p_designacao
                USING ERRCODE = 'unique_violation';
        END IF;

        INSERT INTO estado_ordem(designacao) VALUES (p_designacao)
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE estado_ordem
        SET designacao = COALESCE(p_designacao, designacao)
        WHERE id = p_id;
        v_id := p_id;

    ELSIF v_operacao = 'DELETE' THEN
        -- a tabela não tem ativo nem eliminado_em: só se apaga se não estiver em uso
        SELECT count(*) INTO n FROM ordem_trabalho WHERE estado_ordem_id = p_id;
        IF n > 0 THEN
            RAISE EXCEPTION 'O estado % está atribuído a ordens de trabalho', p_id
                USING ERRCODE = 'object_in_use';
        END IF;

        DELETE FROM estado_ordem WHERE id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    RETURN v_id;
END;
$BODY$;


-- (origem: crud/crud_estado_ordem_ordem_trabalho.sql)
-- Sem estado indicado, a ordem é criada "Em avaliação".
-- Ao criar, a natureza (FISICO ou DIGITAL) é obrigatória: é da encomenda, vale para todos os trabalhos.
-- Ao indicar p_aceite_por, a data de aceitação é preenchida automaticamente.
-- DELETE é lógico: preenche eliminado_em.
DROP FUNCTION IF EXISTS public.fn_ordem_trabalho_crud(character varying, bigint, bigint, bigint, bigint, bigint,
    character varying, character varying, character, smallint, date, text, date,
    timestamptz, timestamptz, timestamptz, text, text);
CREATE OR REPLACE FUNCTION public.fn_ordem_trabalho_crud(
    p_operacao                character varying,
    p_id                      bigint,
    p_cliente_id              bigint            DEFAULT NULL,
    p_criado_por              bigint            DEFAULT NULL,
    p_estado_ordem_id         bigint            DEFAULT NULL,
    p_aceite_por              bigint            DEFAULT NULL,
    p_nome_medico_responsavel character varying DEFAULT NULL,
    p_nome_paciente           character varying DEFAULT NULL,
    p_sexo_paciente           character         DEFAULT NULL,
    p_idade_paciente          smallint          DEFAULT NULL,
    p_data_proxima_consulta   date              DEFAULT NULL,
    p_observacoes             text              DEFAULT NULL,
    p_prazo_entrega           date              DEFAULT NULL,
    p_data_inicio             timestamptz       DEFAULT NULL,
    p_data_conclusao          timestamptz       DEFAULT NULL,
    p_data_entrega            timestamptz       DEFAULT NULL,
    p_motivo_espera           text              DEFAULT NULL,
    p_motivo_rejeicao         text              DEFAULT NULL,
    p_natureza                character varying DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    v_estado   bigint;
    v_motivo   text;
    n          integer;
BEGIN
    IF v_operacao IN ('UPDATE', 'DELETE') THEN
        SELECT count(*) INTO n FROM ordem_trabalho WHERE id = p_id AND eliminado_em IS NULL;
        IF n = 0 THEN
            RAISE EXCEPTION 'A ordem de trabalho % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
    END IF;

    IF v_operacao IN ('CREATE', 'UPDATE') AND p_aceite_por IS NOT NULL THEN
        SELECT count(*) INTO n FROM utilizador
        WHERE id = p_aceite_por AND ativo AND cliente_id IS NULL;
        IF n = 0 THEN
            RAISE EXCEPTION 'A ordem só pode ser aceite por um utilizador ativo do laboratório';
        END IF;
    END IF;

    IF v_operacao = 'CREATE' THEN
        IF p_cliente_id IS NULL OR p_criado_por IS NULL OR p_nome_medico_responsavel IS NULL THEN
            RAISE EXCEPTION 'Tem de indicar o cliente, quem cria a ordem e o médico responsável';
        END IF;

        IF p_natureza IS NULL THEN
            RAISE EXCEPTION 'Tem de indicar a natureza da encomenda (FISICO ou DIGITAL)';
        END IF;

        SELECT count(*) INTO n FROM cliente WHERE id = p_cliente_id AND ativo;
        IF n = 0 THEN
            RAISE EXCEPTION 'O cliente % não existe ou está inativo', p_cliente_id;
        END IF;

        SELECT count(*) INTO n FROM utilizador WHERE id = p_criado_por AND ativo;
        IF n = 0 THEN
            RAISE EXCEPTION 'O utilizador % não existe ou está inativo', p_criado_por;
        END IF;

        IF p_estado_ordem_id IS NULL THEN
            SELECT id INTO v_estado FROM estado_ordem WHERE designacao = 'Em avaliação';
        ELSE
            v_estado := p_estado_ordem_id;
        END IF;

        INSERT INTO ordem_trabalho(cliente_id, criado_por, aceite_por, estado_ordem_id,
                                   nome_medico_responsavel, nome_paciente, sexo_paciente,
                                   idade_paciente, data_proxima_consulta, observacoes,
                                   prazo_entrega, data_aceitacao, data_inicio, data_conclusao,
                                   data_entrega, motivo_espera, motivo_rejeicao, natureza)
        VALUES (p_cliente_id, p_criado_por, p_aceite_por, v_estado,
                p_nome_medico_responsavel, p_nome_paciente, p_sexo_paciente,
                p_idade_paciente, p_data_proxima_consulta, p_observacoes,
                p_prazo_entrega, CASE WHEN p_aceite_por IS NOT NULL THEN now() END,
                p_data_inicio, p_data_conclusao, p_data_entrega, p_motivo_espera,
                p_motivo_rejeicao, upper(p_natureza))
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE ordem_trabalho
        SET estado_ordem_id         = COALESCE(p_estado_ordem_id, estado_ordem_id),
            aceite_por              = COALESCE(p_aceite_por, aceite_por),
            data_aceitacao          = CASE WHEN p_aceite_por IS NOT NULL
                                           THEN COALESCE(data_aceitacao, now())
                                           ELSE data_aceitacao END,
            nome_medico_responsavel = COALESCE(p_nome_medico_responsavel, nome_medico_responsavel),
            nome_paciente           = COALESCE(p_nome_paciente, nome_paciente),
            sexo_paciente           = COALESCE(p_sexo_paciente, sexo_paciente),
            idade_paciente          = COALESCE(p_idade_paciente, idade_paciente),
            data_proxima_consulta   = COALESCE(p_data_proxima_consulta, data_proxima_consulta),
            observacoes             = COALESCE(p_observacoes, observacoes),
            prazo_entrega           = COALESCE(p_prazo_entrega, prazo_entrega),
            data_inicio             = COALESCE(p_data_inicio, data_inicio),
            data_conclusao          = COALESCE(p_data_conclusao, data_conclusao),
            data_entrega            = COALESCE(p_data_entrega, data_entrega),
            motivo_espera           = COALESCE(p_motivo_espera, motivo_espera),
            motivo_rejeicao         = COALESCE(p_motivo_rejeicao, motivo_rejeicao),
            natureza                = COALESCE(upper(p_natureza), natureza)
        WHERE id = p_id;
        v_id := p_id;

    ELSIF v_operacao = 'DELETE' THEN
        UPDATE ordem_trabalho SET eliminado_em = now() WHERE id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    -- regra do modelo físico: no estado "Em espera" o motivo é obrigatório.
    -- Se falhar, a exceção desfaz a operação.
    IF v_operacao IN ('CREATE', 'UPDATE') THEN
        SELECT count(*) INTO n
        FROM ordem_trabalho o
        JOIN estado_ordem e ON e.id = o.estado_ordem_id
        WHERE o.id = v_id AND e.designacao = 'Em espera' AND o.motivo_espera IS NULL;
        IF n > 0 THEN
            RAISE EXCEPTION 'O motivo de espera é obrigatório no estado "Em espera"';
        END IF;
    END IF;

    RETURN v_id;
END;
$BODY$;


-- (origem: crud/crud_tipo_trabalho_trabalho.sql)
-- CREATE, UPDATE e DELETE; devolve o id do registo afetado.
-- Em UPDATE, os parâmetros a NULL mantêm o valor atual.
-- DELETE desativa o tipo (ativo = FALSE); UPDATE com p_ativo = TRUE reativa-o.
DROP FUNCTION IF EXISTS public.fn_tipo_trabalho_crud(character varying, bigint, character varying, text, boolean, character varying);
CREATE OR REPLACE FUNCTION public.fn_tipo_trabalho_crud(
    p_operacao  character varying,
    p_id        bigint,
    p_nome      character varying DEFAULT NULL,
    p_descricao text              DEFAULT NULL,
    p_ativo     boolean           DEFAULT NULL)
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

        INSERT INTO tipo_trabalho(nome, descricao)
        VALUES (p_nome, p_descricao)
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE tipo_trabalho
        SET nome      = COALESCE(p_nome, nome),
            descricao = COALESCE(p_descricao, descricao),
            ativo     = COALESCE(p_ativo, ativo)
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


-- (origem: crud/crud_etapa.sql)
-- Em UPDATE, os parâmetros a NULL mantêm o valor atual.
-- DELETE desativa a etapa; UPDATE com p_ativa = TRUE reativa-a.
CREATE OR REPLACE FUNCTION public.fn_etapa_crud(
    p_operacao  character varying,
    p_id        bigint,
    p_nome      character varying DEFAULT NULL,
    p_descricao text              DEFAULT NULL,
    p_ativa     boolean           DEFAULT NULL)
RETURNS bigint
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_operacao character varying := upper(p_operacao);
    v_id       bigint;
    n          integer;
BEGIN
    IF v_operacao IN ('UPDATE', 'DELETE') THEN
        SELECT count(*) INTO n FROM etapa WHERE id = p_id;
        IF n = 0 THEN
            RAISE EXCEPTION 'A etapa % não existe', p_id
                USING ERRCODE = 'no_data_found';
        END IF;
    END IF;

    IF v_operacao IN ('CREATE', 'UPDATE') THEN
        IF (v_operacao = 'CREATE' AND p_nome IS NULL)
           OR (p_nome IS NOT NULL AND trim(p_nome) = '') THEN
            RAISE EXCEPTION 'Tem de indicar o nome da etapa';
        END IF;

        IF p_nome IS NOT NULL THEN
            SELECT count(*) INTO n FROM etapa
            WHERE nome = p_nome
              AND (v_operacao = 'CREATE' OR id IS DISTINCT FROM p_id);
            IF n > 0 THEN
                RAISE EXCEPTION 'Já existe uma etapa com o nome %', p_nome
                    USING ERRCODE = 'unique_violation';
            END IF;
        END IF;
    END IF;

    IF v_operacao = 'CREATE' THEN
        INSERT INTO etapa(nome, descricao) VALUES (p_nome, p_descricao)
        RETURNING id INTO v_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE etapa
        SET nome      = COALESCE(p_nome, nome),
            descricao = COALESCE(p_descricao, descricao),
            ativa     = COALESCE(p_ativa, ativa)
        WHERE id = p_id;
        v_id := p_id;

    ELSIF v_operacao = 'DELETE' THEN
        UPDATE etapa SET ativa = FALSE WHERE id = p_id;
        v_id := p_id;

    ELSE
        RAISE EXCEPTION 'Operação inválida: % (use CREATE, UPDATE ou DELETE)', p_operacao;
    END IF;

    RETURN v_id;
END;
$BODY$;

-- (origem: crud/crud_tipo_trabalho_trabalho.sql)
-- p_dentes é a lista de dentes (números FDI); em UPDATE substitui a lista anterior.
-- No CREATE são copiadas as etapas configuradas para o tipo de trabalho.
-- A natureza não é do trabalho: é da sua ordem (fn_ordem_trabalho_crud).
-- DELETE é lógico: preenche eliminado_em.
DROP FUNCTION IF EXISTS public.fn_trabalho_crud(character varying, bigint, bigint, bigint, character varying, character varying, smallint[]);
CREATE OR REPLACE FUNCTION public.fn_trabalho_crud(
    p_operacao          character varying,
    p_id                bigint,
    p_ordem_trabalho_id bigint            DEFAULT NULL,
    p_tipo_trabalho_id  bigint            DEFAULT NULL,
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

        SELECT count(*) INTO n FROM tipo_trabalho WHERE id = p_tipo_trabalho_id AND ativo;
        IF n = 0 THEN
            RAISE EXCEPTION 'O tipo de trabalho % não existe ou está inativo', p_tipo_trabalho_id;
        END IF;

        INSERT INTO trabalho(ordem_trabalho_id, tipo_trabalho_id, cor)
        VALUES (p_ordem_trabalho_id, p_tipo_trabalho_id, p_cor)
        RETURNING id INTO v_id;

        -- cópia das etapas do tipo de trabalho (regra do modelo físico)
        INSERT INTO etapa_trabalho(trabalho_id, etapa_id, nome, ordem)
        SELECT v_id, e.id, e.nome, ett.ordem
        FROM etapa_tipo_trabalho ett
        JOIN etapa e ON e.id = ett.etapa_id
        WHERE ett.tipo_trabalho_id = p_tipo_trabalho_id;

    ELSIF v_operacao = 'UPDATE' THEN
        UPDATE trabalho
        SET cor = COALESCE(p_cor, cor)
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


-- ---------------------------------------------------------------------
-- Comunicação: comentários e ficheiros
-- ---------------------------------------------------------------------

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

-- O cliente e o autor são determinados pela API a partir da sessão.
-- A natureza (FISICO ou DIGITAL) é obrigatória e é da encomenda: vale para todos os trabalhos.
-- A data da próxima consulta é obrigatória e não pode já ter passado (conta o dia de Portugal).
-- Os erros dos CRUD propagam-se ao chamador e anulam toda a encomenda.
DROP FUNCTION IF EXISTS public.fn_criar_encomenda(bigint, bigint, character varying, character varying,
    character, smallint, date, text, jsonb);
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


-- #####################################################################
-- 04_procedimentos.sql
-- #####################################################################

-- =====================================================================
-- ABD — Lab CD (DentalLab) — 04. Procedimentos (PL/pgSQL)
--
-- Diferença entre função e procedimento:
--   * uma FUNÇÃO devolve um valor e chama-se com SELECT (ex.: SELECT fn_cliente_crud(...));
--   * um PROCEDIMENTO não devolve nada e chama-se com CALL (ex.: CALL pr_aceitar_ordem(...)).
-- Os procedimentos abaixo são "ações" do dia a dia do laboratório. Por dentro
-- reaproveitam as funções CRUD (03_funcoes.sql), para valerem as mesmas validações.
--
-- Correr depois de 03_funcoes.sql.
-- Erros: seguem a regra dos códigos explicada no início do 03_funcoes.sql.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Utilizador atual (usado pela auditoria)
-- ---------------------------------------------------------------------

-- Guarda quem está a fazer as alterações, para o trigger de auditoria
-- (05_triggers.sql) registar o utilizador em registo_auditoria.
-- O valor só dura até ao fim da transação (terceiro parâmetro do set_config = TRUE).
-- Exemplo:
--   BEGIN;
--   CALL pr_definir_utilizador(1);
--   SELECT fn_cliente_crud('DELETE', 3);   -- fica registado como feito pelo utilizador 1
--   COMMIT;
CREATE OR REPLACE PROCEDURE public.pr_definir_utilizador(
    p_utilizador_id bigint)
LANGUAGE 'plpgsql'
AS $BODY$
BEGIN
    PERFORM set_config('app.utilizador_id', COALESCE(p_utilizador_id::text, ''), TRUE);
END;
$BODY$;


-- ---------------------------------------------------------------------
-- Ordens de trabalho
-- ---------------------------------------------------------------------

-- Muda o estado de uma ordem, indicando o estado pelo nome (ex.: 'Em espera').
-- O motivo é obrigatório nos estados "Em espera" e "Rejeitado".
-- As datas (início, conclusão, entrega) e a notificação à clínica são tratadas
-- pelos triggers da tabela ordem_trabalho.
CREATE OR REPLACE PROCEDURE public.pr_mudar_estado_ordem(
    p_ordem_id      bigint,
    p_utilizador_id bigint,
    p_estado        character varying,
    p_motivo        text DEFAULT NULL)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_estado_id    bigint;
    v_estado_atual character varying;
    v_valido       boolean;
BEGIN
    -- Bloqueia a ordem até ao fim da transação: se duas pessoas mudarem a mesma ordem ao mesmo
    -- tempo, a segunda espera pela primeira e depois já vê o estado novo (e recebe o erro certo).
    PERFORM 1 FROM ordem_trabalho WHERE id = p_ordem_id FOR UPDATE;

    SELECT id INTO v_estado_id FROM estado_ordem WHERE designacao = p_estado;
    IF v_estado_id IS NULL THEN
        RAISE EXCEPTION 'O estado "%" não existe', p_estado;
    END IF;

    SELECT e.designacao INTO v_estado_atual
    FROM ordem_trabalho o
    JOIN estado_ordem e ON e.id = o.estado_ordem_id
    WHERE o.id = p_ordem_id AND o.eliminado_em IS NULL;

    IF v_estado_atual IS NULL THEN
        RAISE EXCEPTION 'A ordem de trabalho % não existe', p_ordem_id
            USING ERRCODE = 'no_data_found';
    END IF;

    -- só as mudanças que fazem sentido; "Por iniciar" vem do pr_aceitar_ordem
    -- e as mudanças automáticas das etapas são feitas pelos triggers (UPDATE direto)
    v_valido := CASE v_estado_atual
        WHEN 'Em avaliação'     THEN p_estado = 'Rejeitado'
        WHEN 'Por iniciar'      THEN p_estado IN ('Em processamento', 'Em espera')
        WHEN 'Em processamento' THEN p_estado IN ('Em espera', 'Em prova', 'Concluído')
        WHEN 'Em espera'        THEN p_estado IN ('Por iniciar', 'Em processamento')
        WHEN 'Em prova'         THEN p_estado = 'Em processamento'
        WHEN 'Concluído'        THEN p_estado = 'Entregue'
        ELSE FALSE
    END;

    IF NOT v_valido THEN
        RAISE EXCEPTION 'Não é possível mudar a ordem de "%" para "%"', v_estado_atual, p_estado
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    IF p_estado IN ('Em espera', 'Rejeitado') AND (p_motivo IS NULL OR trim(p_motivo) = '') THEN
        RAISE EXCEPTION 'Tem de indicar o motivo para o estado "%"', p_estado;
    END IF;

    CALL pr_definir_utilizador(p_utilizador_id);

    -- a fn_ordem_trabalho_crud confirma que a ordem existe e não foi eliminada
    PERFORM fn_ordem_trabalho_crud(
        p_operacao        => 'UPDATE',
        p_id              => p_ordem_id,
        p_estado_ordem_id => v_estado_id,
        p_motivo_espera   => CASE WHEN p_estado = 'Em espera' THEN p_motivo END,
        p_motivo_rejeicao => CASE WHEN p_estado = 'Rejeitado' THEN p_motivo END);
END;
$BODY$;


-- O laboratório aceita uma ordem que está "Em avaliação": fica "Por iniciar",
-- com o prazo de entrega e quem a aceitou (a data de aceitação é preenchida
-- pela fn_ordem_trabalho_crud).
CREATE OR REPLACE PROCEDURE public.pr_aceitar_ordem(
    p_ordem_id   bigint,
    p_aceite_por bigint,
    p_prazo      date)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_estado character varying;
BEGIN
    -- Bloqueia a ordem até ao fim da transação: se duas pessoas aceitarem a mesma ordem ao mesmo
    -- tempo, a segunda espera pela primeira e depois já vê o estado novo (e recebe o erro certo).
    PERFORM 1 FROM ordem_trabalho WHERE id = p_ordem_id FOR UPDATE;

    SELECT e.designacao INTO v_estado
    FROM ordem_trabalho o
    JOIN estado_ordem e ON e.id = o.estado_ordem_id
    WHERE o.id = p_ordem_id AND o.eliminado_em IS NULL;

    IF v_estado IS NULL THEN
        RAISE EXCEPTION 'A ordem de trabalho % não existe', p_ordem_id
            USING ERRCODE = 'no_data_found';
    END IF;
    IF v_estado <> 'Em avaliação' THEN
        RAISE EXCEPTION 'Só se aceitam ordens "Em avaliação" (esta está "%")', v_estado
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
    IF p_prazo IS NULL OR p_prazo < current_date THEN
        RAISE EXCEPTION 'Tem de indicar um prazo de entrega a partir de hoje';
    END IF;

    CALL pr_definir_utilizador(p_aceite_por);

    -- a fn_ordem_trabalho_crud confirma que quem aceita é do laboratório e está ativo
    PERFORM fn_ordem_trabalho_crud(
        p_operacao        => 'UPDATE',
        p_id              => p_ordem_id,
        p_estado_ordem_id => (SELECT id FROM estado_ordem WHERE designacao = 'Por iniciar'),
        p_aceite_por      => p_aceite_por,
        p_prazo_entrega   => p_prazo);
END;
$BODY$;


-- Reabre um trabalho cuja ordem já está "Concluído" ou "Entregue" (ex.: a clínica
-- devolveu-o para corrigir). Tudo numa só transação:
--   * a ordem volta a "Em processamento", com o prazo novo, e perde as datas de
--     conclusão e de entrega (voltam a ser preenchidas quando acabar outra vez);
--   * cada etapa de p_etapas (ids de etapa_trabalho deste trabalho) repete-se:
--     é criada uma etapa nova no fim do trabalho, por iniciar, com o mesmo nome;
--   * o motivo fica como nota interna do trabalho.
-- Quando as etapas novas forem concluídas, o trigger trg_etapa_trabalho_atualizar_ordem
-- passa a ordem outra vez para "Concluído".
CREATE OR REPLACE PROCEDURE public.pr_reabrir_trabalho(
    p_trabalho_id   bigint,
    p_utilizador_id bigint,
    p_motivo        text,
    p_prazo_entrega date,
    p_etapas        bigint[])
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_ordem_id bigint;
    v_estado   character varying;
    v_etapa    etapa_trabalho%ROWTYPE;
    i          integer;
    n          integer;
BEGIN
    SELECT o.id, e.designacao INTO v_ordem_id, v_estado
    FROM trabalho t
    JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id AND o.eliminado_em IS NULL
    JOIN estado_ordem e   ON e.id = o.estado_ordem_id
    WHERE t.id = p_trabalho_id AND t.eliminado_em IS NULL
    FOR UPDATE OF o;

    IF v_ordem_id IS NULL THEN
        RAISE EXCEPTION 'O trabalho % não existe', p_trabalho_id
            USING ERRCODE = 'no_data_found';
    END IF;
    IF v_estado NOT IN ('Concluído', 'Entregue') THEN
        RAISE EXCEPTION 'Só se reabrem trabalhos de ordens concluídas ou entregues (esta está "%")', v_estado
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    SELECT count(*) INTO n FROM utilizador
    WHERE id = p_utilizador_id AND ativo AND cliente_id IS NULL;
    IF n = 0 THEN
        RAISE EXCEPTION 'O trabalho só pode ser reaberto por um utilizador ativo do laboratório';
    END IF;

    IF p_motivo IS NULL OR trim(p_motivo) = '' THEN
        RAISE EXCEPTION 'Tem de indicar o motivo da reabertura';
    END IF;
    IF p_prazo_entrega IS NULL OR p_prazo_entrega < current_date THEN
        RAISE EXCEPTION 'Tem de indicar um prazo de entrega a partir de hoje';
    END IF;
    IF p_etapas IS NULL OR array_length(p_etapas, 1) IS NULL THEN
        RAISE EXCEPTION 'Tem de indicar pelo menos uma etapa a repetir';
    END IF;

    CALL pr_definir_utilizador(p_utilizador_id);

    -- a ordem volta a produção com o prazo novo
    PERFORM fn_ordem_trabalho_crud(
        p_operacao        => 'UPDATE',
        p_id              => v_ordem_id,
        p_estado_ordem_id => (SELECT id FROM estado_ordem WHERE designacao = 'Em processamento'),
        p_prazo_entrega   => p_prazo_entrega);

    -- a fn_ordem_trabalho_crud não apaga datas (NULL quer dizer "fica como está")
    UPDATE ordem_trabalho
    SET data_conclusao = NULL,
        data_entrega   = NULL
    WHERE id = v_ordem_id;

    -- as etapas a repetir, pela ordem em que vêm na lista
    FOR i IN 1..array_length(p_etapas, 1) LOOP
        SELECT * INTO v_etapa FROM etapa_trabalho
        WHERE id = p_etapas[i] AND trabalho_id = p_trabalho_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'A etapa % não pertence ao trabalho %', p_etapas[i], p_trabalho_id;
        END IF;

        -- sem p_ordem, a fn_etapa_trabalho_crud põe a etapa a seguir à última
        PERFORM fn_etapa_trabalho_crud(
            p_operacao    => 'CREATE',
            p_id          => NULL,
            p_trabalho_id => p_trabalho_id,
            p_etapa_id    => v_etapa.etapa_id,
            p_nome        => v_etapa.nome);
    END LOOP;

    -- o motivo fica como nota interna do trabalho (só o laboratório a vê)
    PERFORM fn_comentario_crud(
        p_operacao      => 'CREATE',
        p_id            => NULL,
        p_trabalho_id   => p_trabalho_id,
        p_utilizador_id => p_utilizador_id,
        p_conteudo      => 'Trabalho reaberto: ' || trim(p_motivo));
END;
$BODY$;


-- ---------------------------------------------------------------------
-- Tipos de trabalho
-- ---------------------------------------------------------------------

-- Define (ou redefine) a lista ordenada de etapas de um tipo de trabalho.
-- p_etapas é a lista de ids da tabela etapa, pela ordem em que se fazem
-- (a mesma etapa pode repetir-se, ex.: duas provas).
-- A lista anterior é apagada e substituída. Os trabalhos já criados não mudam,
-- porque guardam a sua própria cópia em etapa_trabalho.
CREATE OR REPLACE PROCEDURE public.pr_definir_etapas_tipo_trabalho(
    p_tipo_trabalho_id bigint,
    p_etapas           bigint[])
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    n integer;
    i integer;
BEGIN
    SELECT count(*) INTO n FROM tipo_trabalho WHERE id = p_tipo_trabalho_id;
    IF n = 0 THEN
        RAISE EXCEPTION 'O tipo de trabalho % não existe', p_tipo_trabalho_id
            USING ERRCODE = 'no_data_found';
    END IF;

    IF p_etapas IS NULL OR array_length(p_etapas, 1) IS NULL THEN
        RAISE EXCEPTION 'Tem de indicar pelo menos uma etapa';
    END IF;

    DELETE FROM etapa_tipo_trabalho WHERE tipo_trabalho_id = p_tipo_trabalho_id;

    FOR i IN 1..array_length(p_etapas, 1) LOOP
        SELECT count(*) INTO n FROM etapa WHERE id = p_etapas[i] AND ativa;
        IF n = 0 THEN
            RAISE EXCEPTION 'A etapa % não existe ou está inativa', p_etapas[i];
        END IF;

        INSERT INTO etapa_tipo_trabalho(tipo_trabalho_id, ordem, etapa_id)
        VALUES (p_tipo_trabalho_id, i, p_etapas[i]);
    END LOOP;
END;
$BODY$;


-- ---------------------------------------------------------------------
-- Etapas de cada trabalho (produção)
-- ---------------------------------------------------------------------

-- Um colaborador começa uma etapa: fica responsável por ela e a data de início é agora.
-- O trigger trg_etapa_trabalho_validar_inicio impede começar uma etapa
-- antes de as anteriores estarem concluídas.
CREATE OR REPLACE PROCEDURE public.pr_iniciar_etapa(
    p_etapa_trabalho_id bigint,
    p_responsavel_id    bigint)
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_inicio timestamptz;
    n        integer;
BEGIN
    -- Bloqueia a etapa até ao fim da transação: se duas pessoas a assumirem ao mesmo tempo,
    -- a segunda espera pela primeira e depois já a vê iniciada (e recebe o erro).
    PERFORM 1 FROM etapa_trabalho WHERE id = p_etapa_trabalho_id FOR UPDATE;

    SELECT count(*), max(data_inicio) INTO n, v_inicio
    FROM etapa_trabalho WHERE id = p_etapa_trabalho_id;
    IF n = 0 THEN
        RAISE EXCEPTION 'A etapa de trabalho % não existe', p_etapa_trabalho_id
            USING ERRCODE = 'no_data_found';
    END IF;
    IF v_inicio IS NOT NULL THEN
        RAISE EXCEPTION 'Esta etapa já foi iniciada'
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    CALL pr_definir_utilizador(p_responsavel_id);

    -- a fn_etapa_trabalho_crud confirma que o responsável é do laboratório e está ativo
    PERFORM fn_etapa_trabalho_crud(
        p_operacao       => 'UPDATE',
        p_id             => p_etapa_trabalho_id,
        p_responsavel_id => p_responsavel_id,
        p_data_inicio    => now());
END;
$BODY$;


-- O responsável dá a etapa por concluída. Só se concluem etapas já iniciadas.
-- Suporta atribuição da próxima etapa ('livre', 'eu', 'outro') e destino ('avancar', 'prova').
-- Com 'eu' e 'avancar', a etapa seguinte fica logo iniciada por quem concluiu (não é preciso assumi-la).
-- p_nota: nota de transição (opcional), guardada como nota interna do trabalho, ligada à etapa concluída.
DROP PROCEDURE IF EXISTS public.pr_concluir_etapa(bigint, bigint);
DROP PROCEDURE IF EXISTS public.pr_concluir_etapa(bigint, bigint, character varying, bigint, character varying);

CREATE OR REPLACE PROCEDURE public.pr_concluir_etapa(
    IN p_etapa_trabalho_id bigint,
    IN p_utilizador_id bigint,
    IN p_atribuicao character varying DEFAULT 'livre',
    IN p_colaborador_id bigint DEFAULT NULL,
    IN p_destino character varying DEFAULT 'avancar',
    IN p_nota text DEFAULT NULL
)
LANGUAGE plpgsql
AS $procedure$
DECLARE
    v_etapa etapa_trabalho%ROWTYPE;
    v_ordem_trabalho_id bigint;
    v_cargo_designacao character varying;
    v_seguinte_id bigint;
    v_novo_responsavel_id bigint;
BEGIN
    -- 1. Verificar se a etapa existe e obter o seu estado atual.
    --    FOR UPDATE: bloqueia a etapa até ao fim da transação (concluir duas vezes ao mesmo tempo:
    --    o segundo pedido espera e depois já a vê concluída).
    SELECT *
      INTO v_etapa
      FROM etapa_trabalho
     WHERE id = p_etapa_trabalho_id
       FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'A etapa de trabalho % não existe', p_etapa_trabalho_id
            USING ERRCODE = 'no_data_found';
    END IF;

    -- 2. Verificar se já foi iniciada e ainda não foi concluída
    IF v_etapa.data_inicio IS NULL THEN
        RAISE EXCEPTION 'A etapa "%" ainda não foi iniciada', v_etapa.nome
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    IF v_etapa.data_conclusao IS NOT NULL THEN
        RAISE EXCEPTION 'A etapa "%" já está concluída', v_etapa.nome
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    -- 3. Obter a ordem do trabalho e o cargo de quem está a concluir
    SELECT t.ordem_trabalho_id
      INTO v_ordem_trabalho_id
      FROM trabalho t
     WHERE t.id = v_etapa.trabalho_id;

    SELECT c.designacao
      INTO v_cargo_designacao
      FROM utilizador u
      LEFT JOIN cargo c ON c.id = u.cargo_id
     WHERE u.id = p_utilizador_id;

    -- 4. Só quem assumiu a etapa (ou um Administrador) a pode concluir
    IF COALESCE(v_cargo_designacao, '') <> 'Administrador'
       AND v_etapa.responsavel_id IS DISTINCT FROM p_utilizador_id THEN
        RAISE EXCEPTION 'Só quem assumiu a etapa a pode concluir'
            USING ERRCODE = '42501';
    END IF;

    -- 5. Validar parâmetros de atribuição e destino
    IF p_atribuicao IS NULL OR p_atribuicao NOT IN ('livre', 'eu', 'outro') THEN
        RAISE EXCEPTION 'Atribuição inválida: %', COALESCE(p_atribuicao, 'NULL')
            USING ERRCODE = '22023';
    END IF;

    IF p_atribuicao = 'outro' AND p_colaborador_id IS NULL THEN
        RAISE EXCEPTION 'Indique o colaborador_id de quem fica com a etapa seguinte'
            USING ERRCODE = '22023';
    END IF;

    IF p_destino IS NULL OR p_destino NOT IN ('avancar', 'prova') THEN
        RAISE EXCEPTION 'Destino inválido: %', COALESCE(p_destino, 'NULL')
            USING ERRCODE = '22023';
    END IF;

    -- 6. Definir utilizador da sessão para auditoria/triggers e concluir etapa atual
    CALL pr_definir_utilizador(p_utilizador_id);

    PERFORM fn_etapa_trabalho_crud(
        p_operacao       => 'UPDATE',
        p_id             => p_etapa_trabalho_id,
        p_data_conclusao => now()
    );

    -- 6b. A nota de transição (se vier) fica como nota interna do trabalho, ligada à etapa concluída
    IF p_nota IS NOT NULL AND trim(p_nota) <> '' THEN
        PERFORM fn_comentario_crud(
            p_operacao          => 'CREATE',
            p_id                => NULL,
            p_trabalho_id       => v_etapa.trabalho_id,
            p_utilizador_id     => p_utilizador_id,
            p_conteudo          => trim(p_nota),
            p_etapa_trabalho_id => p_etapa_trabalho_id
        );
    END IF;

    -- 7. Se não ficar 'livre', atribuir a próxima etapa por concluir do mesmo trabalho
    IF p_atribuicao <> 'livre' THEN
        SELECT id
          INTO v_seguinte_id
          FROM etapa_trabalho
         WHERE trabalho_id = v_etapa.trabalho_id
           AND ordem > v_etapa.ordem
           AND data_conclusao IS NULL
         ORDER BY ordem ASC
         LIMIT 1;

        IF v_seguinte_id IS NOT NULL THEN
            v_novo_responsavel_id := CASE
                WHEN p_atribuicao = 'eu' THEN p_utilizador_id
                ELSE p_colaborador_id
            END;

            -- fn_etapa_trabalho_crud confirma que o responsável é do laboratório e está ativo.
            -- Com 'eu' e 'avancar', a etapa seguinte fica logo iniciada (como no pr_iniciar_etapa);
            -- o trigger trg_etapa_trabalho_validar_inicio confirma que a anterior está concluída.
            -- Com 'outro', ou se vai à prova, fica só atribuída (a pessoa inicia-a quando puder).
            PERFORM fn_etapa_trabalho_crud(
                p_operacao       => 'UPDATE',
                p_id             => v_seguinte_id,
                p_responsavel_id => v_novo_responsavel_id,
                p_data_inicio    => CASE
                    WHEN p_atribuicao = 'eu' AND p_destino = 'avancar' THEN now()
                END
            );
        END IF;
    END IF;

    -- 8. Se o destino for 'prova', mudar o estado da ordem para 'Em prova'
    IF p_destino = 'prova' THEN
        CALL pr_mudar_estado_ordem(v_ordem_trabalho_id, p_utilizador_id, 'Em prova');
    END IF;
END;
$procedure$;

-- ---------------------------------------------------------------------
-- Notificações
-- ---------------------------------------------------------------------

-- Marca como lidas as notificações de um utilizador.
-- Com p_notificacao_id marca só essa; sem ele (NULL) marca todas as que estão por ler.
CREATE OR REPLACE PROCEDURE public.pr_marcar_notificacoes_lidas(
    p_utilizador_id  bigint,
    p_notificacao_id bigint DEFAULT NULL)
LANGUAGE 'plpgsql'
AS $BODY$
BEGIN
    UPDATE notificacao
    SET data_leitura = now()
    WHERE utilizador_id = p_utilizador_id
      AND data_leitura IS NULL
      AND (p_notificacao_id IS NULL OR id = p_notificacao_id);
END;
$BODY$;


-- #####################################################################
-- 05_triggers.sql
-- #####################################################################

-- =====================================================================
-- ABD — Lab CD (DentalLab) — 05. Triggers
--
-- Em PostgreSQL um trigger tem duas partes:
--   1. uma FUNÇÃO DE TRIGGER (RETURNS trigger), com o código a executar;
--   2. o CREATE TRIGGER, que liga essa função a uma tabela e a um evento
--      (INSERT, UPDATE, DELETE), antes (BEFORE) ou depois (AFTER) da operação.
-- Dentro da função existem as variáveis NEW (linha nova) e OLD (linha antiga),
-- TG_OP ('INSERT', 'UPDATE' ou 'DELETE') e TG_TABLE_NAME (nome da tabela).
--
-- BEFORE: pode alterar NEW antes de gravar (ou cancelar com RAISE EXCEPTION).
-- AFTER : a linha já está gravada; serve para registar ou mexer noutras tabelas.
-- Os erros (RAISE EXCEPTION) seguem a regra dos códigos explicada no início do 03_funcoes.sql.
--
-- Lista:
--   T1 trg_<tabela>_auditoria                 auditoria de várias tabelas (também os ficheiros)
--   T2 trg_ordem_trabalho_datas               datas automáticas pelo estado
--   T3 trg_ordem_trabalho_notificar_estado    avisa a clínica quando o estado muda
--   T4 trg_ordem_trabalho_notificar_nova      avisa os administradores de uma ordem nova
--   T5 trg_trabalho_validar_ordem             não deixa juntar trabalhos a ordens fechadas
--   T6 trg_etapa_trabalho_validar_inicio      etapas só em ordens aceites e pela ordem certa
--   T7 trg_etapa_trabalho_atualizar_ordem     o progresso das etapas muda o estado da ordem
--   T8 trg_comentario_data_edicao             data de edição dos comentários
--   T9 trg_comentario_notificar               avisa a outra parte de uma mensagem nova na ordem
--   T10 trg_etapa_trabalho_notificar_atribuicao  avisa quem ficou com uma etapa
--
-- Correr depois de 04_procedimentos.sql.
-- =====================================================================


-- ---------------------------------------------------------------------
-- T1. Auditoria
-- Cada INSERT, UPDATE ou DELETE nas tabelas principais fica guardado em
-- registo_auditoria, com os valores antes e depois (em JSON).
-- O utilizador vem de pr_definir_utilizador (04_procedimentos.sql);
-- se não tiver sido definido, fica NULL.
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.fn_trg_auditoria()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_antes  jsonb;
    v_depois jsonb;
    v_id     bigint;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        -- o hash da password nunca vai para a auditoria
        v_antes := to_jsonb(OLD) - 'password_hash';
    END IF;
    IF TG_OP IN ('INSERT', 'UPDATE') THEN
        v_depois := to_jsonb(NEW) - 'password_hash';
    END IF;

    -- A password mudou (só acontece na tabela utilizador): fica registado que mudou, nunca o hash.
    -- Sem isto, uma mudança só da password parecia um UPDATE sem alterações e não ficava registada.
    -- Usa-se to_jsonb(...) ->> 'password_hash' porque as outras tabelas não têm essa coluna (dá NULL).
    IF TG_OP = 'UPDATE'
       AND (to_jsonb(OLD) ->> 'password_hash') IS DISTINCT FROM (to_jsonb(NEW) ->> 'password_hash') THEN
        v_depois := v_depois || jsonb_build_object('password_alterada', TRUE);
    END IF;

    -- UPDATE que não mudou nada: não regista
    IF TG_OP = 'UPDATE' AND v_antes = v_depois THEN
        RETURN NULL;
    END IF;

    v_id := (COALESCE(v_depois, v_antes) ->> 'id')::bigint;

    INSERT INTO registo_auditoria(utilizador_id, acao, entidade_afetada, id_entidade_afetada,
                                  valores_anteriores, valores_posteriores)
    VALUES (NULLIF(current_setting('app.utilizador_id', TRUE), '')::bigint,
            TG_OP, TG_TABLE_NAME, v_id, v_antes, v_depois);

    -- num trigger AFTER o valor devolvido é ignorado
    RETURN NULL;
END;
$BODY$;

-- A mesma função serve para todas as tabelas (todas têm a coluna id).
CREATE TRIGGER trg_cargo_auditoria
    AFTER INSERT OR UPDATE OR DELETE ON cargo
    FOR EACH ROW EXECUTE FUNCTION fn_trg_auditoria();

CREATE TRIGGER trg_utilizador_auditoria
    AFTER INSERT OR UPDATE OR DELETE ON utilizador
    FOR EACH ROW EXECUTE FUNCTION fn_trg_auditoria();

CREATE TRIGGER trg_laboratorio_auditoria
    AFTER INSERT OR UPDATE OR DELETE ON laboratorio
    FOR EACH ROW EXECUTE FUNCTION fn_trg_auditoria();

CREATE TRIGGER trg_cliente_auditoria
    AFTER INSERT OR UPDATE OR DELETE ON cliente
    FOR EACH ROW EXECUTE FUNCTION fn_trg_auditoria();

CREATE TRIGGER trg_alteracao_cliente_auditoria
    AFTER INSERT OR UPDATE OR DELETE ON alteracao_cliente
    FOR EACH ROW EXECUTE FUNCTION fn_trg_auditoria();

CREATE TRIGGER trg_estado_ordem_auditoria
    AFTER INSERT OR UPDATE OR DELETE ON estado_ordem
    FOR EACH ROW EXECUTE FUNCTION fn_trg_auditoria();

CREATE TRIGGER trg_ordem_trabalho_auditoria
    AFTER INSERT OR UPDATE OR DELETE ON ordem_trabalho
    FOR EACH ROW EXECUTE FUNCTION fn_trg_auditoria();

CREATE TRIGGER trg_tipo_trabalho_auditoria
    AFTER INSERT OR UPDATE OR DELETE ON tipo_trabalho
    FOR EACH ROW EXECUTE FUNCTION fn_trg_auditoria();

CREATE TRIGGER trg_trabalho_auditoria
    AFTER INSERT OR UPDATE OR DELETE ON trabalho
    FOR EACH ROW EXECUTE FUNCTION fn_trg_auditoria();

CREATE TRIGGER trg_etapa_trabalho_auditoria
    AFTER INSERT OR UPDATE OR DELETE ON etapa_trabalho
    FOR EACH ROW EXECUTE FUNCTION fn_trg_auditoria();

CREATE TRIGGER trg_ficheiro_auditoria
    AFTER INSERT OR UPDATE OR DELETE ON ficheiro
    FOR EACH ROW EXECUTE FUNCTION fn_trg_auditoria();


-- ---------------------------------------------------------------------
-- T2. Datas automáticas da ordem
-- Quando o estado de uma ordem muda, preenche a data correspondente
-- (só se ainda estiver vazia, para não apagar a data original).
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.fn_trg_ordem_trabalho_datas()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_estado character varying;
BEGIN
    SELECT designacao INTO v_estado FROM estado_ordem WHERE id = NEW.estado_ordem_id;

    IF v_estado = 'Em processamento' THEN
        NEW.data_inicio := COALESCE(NEW.data_inicio, now());
    ELSIF v_estado = 'Concluído' THEN
        NEW.data_conclusao := COALESCE(NEW.data_conclusao, now());
    ELSIF v_estado = 'Entregue' THEN
        NEW.data_conclusao := COALESCE(NEW.data_conclusao, now());
        NEW.data_entrega   := COALESCE(NEW.data_entrega, now());
    END IF;

    -- num trigger BEFORE, o que se devolve é o que fica gravado
    RETURN NEW;
END;
$BODY$;

CREATE TRIGGER trg_ordem_trabalho_datas
    BEFORE UPDATE OF estado_ordem_id ON ordem_trabalho
    FOR EACH ROW
    WHEN (OLD.estado_ordem_id IS DISTINCT FROM NEW.estado_ordem_id)
    EXECUTE FUNCTION fn_trg_ordem_trabalho_datas();


-- ---------------------------------------------------------------------
-- T3. Notificar a clínica quando o estado da ordem muda
-- Cria uma notificação (o "sininho") para cada conta ativa da clínica.
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.fn_trg_ordem_trabalho_notificar_estado()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_estado character varying;
BEGIN
    SELECT designacao INTO v_estado FROM estado_ordem WHERE id = NEW.estado_ordem_id;

    INSERT INTO notificacao(utilizador_id, ordem_trabalho_id, mensagem)
    SELECT u.id, NEW.id,
           format('A ordem n.º %s passou para o estado "%s".', NEW.id, v_estado)
    FROM utilizador u
    WHERE u.cliente_id = NEW.cliente_id AND u.ativo;

    RETURN NULL;
END;
$BODY$;

CREATE TRIGGER trg_ordem_trabalho_notificar_estado
    AFTER UPDATE OF estado_ordem_id ON ordem_trabalho
    FOR EACH ROW
    WHEN (OLD.estado_ordem_id IS DISTINCT FROM NEW.estado_ordem_id)
    EXECUTE FUNCTION fn_trg_ordem_trabalho_notificar_estado();


-- ---------------------------------------------------------------------
-- T4. Notificar os administradores de uma ordem nova
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.fn_trg_ordem_trabalho_notificar_nova()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_cliente character varying;
BEGIN
    SELECT nome INTO v_cliente FROM cliente WHERE id = NEW.cliente_id;

    INSERT INTO notificacao(utilizador_id, ordem_trabalho_id, mensagem)
    SELECT u.id, NEW.id,
           format('Nova ordem n.º %s de %s, para avaliar.', NEW.id, v_cliente)
    FROM utilizador u
    JOIN cargo c ON c.id = u.cargo_id
    WHERE c.designacao = 'Administrador' AND u.ativo;

    RETURN NULL;
END;
$BODY$;

CREATE TRIGGER trg_ordem_trabalho_notificar_nova
    AFTER INSERT ON ordem_trabalho
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_ordem_trabalho_notificar_nova();


-- ---------------------------------------------------------------------
-- T5. Não deixar juntar trabalhos a ordens fechadas
-- Uma ordem rejeitada, concluída ou entregue já não recebe trabalhos novos.
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.fn_trg_trabalho_validar_ordem()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_estado character varying;
BEGIN
    SELECT e.designacao INTO v_estado
    FROM ordem_trabalho o
    JOIN estado_ordem e ON e.id = o.estado_ordem_id
    WHERE o.id = NEW.ordem_trabalho_id;

    IF v_estado IN ('Rejeitado', 'Concluído', 'Entregue') THEN
        RAISE EXCEPTION 'Não é possível juntar trabalhos a uma ordem no estado "%"', v_estado
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    RETURN NEW;
END;
$BODY$;

CREATE TRIGGER trg_trabalho_validar_ordem
    BEFORE INSERT ON trabalho
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_trabalho_validar_ordem();


-- ---------------------------------------------------------------------
-- T6. As etapas de um trabalho fazem-se por ordem
-- Uma etapa só pode começar se a ordem já tiver sido aceite (e ainda não
-- estiver fechada) e quando todas as etapas anteriores estiverem concluídas.
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.fn_trg_etapa_trabalho_validar_inicio()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_estado   character varying;
    v_anterior character varying;
BEGIN
    -- estado da ordem a que pertence o trabalho
    SELECT e.designacao INTO v_estado
    FROM trabalho t
    JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id
    JOIN estado_ordem e   ON e.id = o.estado_ordem_id
    WHERE t.id = NEW.trabalho_id;

    IF v_estado NOT IN ('Por iniciar', 'Em processamento', 'Em prova') THEN
        RAISE EXCEPTION 'Não é possível começar etapas de uma ordem no estado "%"', v_estado
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    -- primeira etapa anterior que ainda não está concluída (se houver)
    SELECT nome INTO v_anterior
    FROM etapa_trabalho
    WHERE trabalho_id = NEW.trabalho_id
      AND ordem < NEW.ordem
      AND data_conclusao IS NULL
    ORDER BY ordem
    LIMIT 1;

    IF v_anterior IS NOT NULL THEN
        RAISE EXCEPTION 'Antes de começar "%" tem de concluir a etapa "%"', NEW.nome, v_anterior
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    RETURN NEW;
END;
$BODY$;

CREATE TRIGGER trg_etapa_trabalho_validar_inicio
    BEFORE UPDATE OF data_inicio ON etapa_trabalho
    FOR EACH ROW
    WHEN (OLD.data_inicio IS NULL AND NEW.data_inicio IS NOT NULL)
    EXECUTE FUNCTION fn_trg_etapa_trabalho_validar_inicio();


-- ---------------------------------------------------------------------
-- T7. O progresso das etapas muda o estado da ordem
--   * quando começa a primeira etapa, a ordem "Por iniciar" passa a "Em processamento";
--   * a prova clínica não pára a produção: se a ordem está "Em prova" e uma etapa
--     começa ou termina, a ordem volta a "Em processamento";
--   * quando termina a última etapa de todos os trabalhos, a ordem passa a "Concluído".
-- Este UPDATE à ordem dispara, por sua vez, os triggers T1, T2 e T3.
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.fn_trg_etapa_trabalho_atualizar_ordem()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_ordem_id bigint;
    v_estado   character varying;
    n          integer;
BEGIN
    SELECT o.id, e.designacao INTO v_ordem_id, v_estado
    FROM trabalho t
    JOIN ordem_trabalho o ON o.id = t.ordem_trabalho_id
    JOIN estado_ordem e   ON e.id = o.estado_ordem_id
    WHERE t.id = NEW.trabalho_id;

    -- uma etapa começou (na primeira, ou depois da prova)
    IF OLD.data_inicio IS NULL AND NEW.data_inicio IS NOT NULL
       AND v_estado IN ('Por iniciar', 'Em prova') THEN
        UPDATE ordem_trabalho
        SET estado_ordem_id = (SELECT id FROM estado_ordem WHERE designacao = 'Em processamento')
        WHERE id = v_ordem_id;
    END IF;

    -- uma etapa terminou: ainda há etapas por concluir nesta ordem?
    IF OLD.data_conclusao IS NULL AND NEW.data_conclusao IS NOT NULL THEN
        SELECT count(*) INTO n
        FROM etapa_trabalho et
        JOIN trabalho t ON t.id = et.trabalho_id
        WHERE t.ordem_trabalho_id = v_ordem_id
          AND t.eliminado_em IS NULL
          AND et.data_conclusao IS NULL;

        IF n = 0 THEN
            UPDATE ordem_trabalho
            SET estado_ordem_id = (SELECT id FROM estado_ordem WHERE designacao = 'Concluído')
            WHERE id = v_ordem_id;
        -- ainda há etapas: se estava na prova, a produção continua
        ELSIF v_estado = 'Em prova' THEN
            UPDATE ordem_trabalho
            SET estado_ordem_id = (SELECT id FROM estado_ordem WHERE designacao = 'Em processamento')
            WHERE id = v_ordem_id;
        END IF;
    END IF;

    RETURN NULL;
END;
$BODY$;

CREATE TRIGGER trg_etapa_trabalho_atualizar_ordem
    AFTER UPDATE OF data_inicio, data_conclusao ON etapa_trabalho
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_etapa_trabalho_atualizar_ordem();


-- ---------------------------------------------------------------------
-- T8. Data de edição dos comentários
-- Sempre que o texto de um comentário muda, guarda a data da edição.
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.fn_trg_comentario_data_edicao()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
BEGIN
    NEW.data_edicao := now();
    RETURN NEW;
END;
$BODY$;

CREATE TRIGGER trg_comentario_data_edicao
    BEFORE UPDATE OF conteudo ON comentario
    FOR EACH ROW
    WHEN (OLD.conteudo IS DISTINCT FROM NEW.conteudo)
    EXECUTE FUNCTION fn_trg_comentario_data_edicao();


-- ---------------------------------------------------------------------
-- T9. Avisar a outra parte de uma mensagem nova na ordem
-- As mensagens da ordem (ordem_trabalho_id) são a conversa entre a clínica e o laboratório:
--   * a clínica escreve: avisa os administradores;
--   * o laboratório escreve: avisa as contas ativas da clínica.
-- As notas internas de um trabalho (trabalho_id) não avisam ninguém: a clínica não as vê.
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.fn_trg_comentario_notificar()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_cargo_autor character varying;
    v_cliente_id  bigint;
    v_cliente     character varying;
BEGIN
    SELECT c.designacao INTO v_cargo_autor
    FROM utilizador u
    JOIN cargo c ON c.id = u.cargo_id
    WHERE u.id = NEW.utilizador_id;

    SELECT o.cliente_id, cl.nome INTO v_cliente_id, v_cliente
    FROM ordem_trabalho o
    JOIN cliente cl ON cl.id = o.cliente_id
    WHERE o.id = NEW.ordem_trabalho_id;

    IF v_cargo_autor = 'Cliente' THEN
        INSERT INTO notificacao(utilizador_id, ordem_trabalho_id, mensagem)
        SELECT u.id, NEW.ordem_trabalho_id,
               format('Nova mensagem de %s na ordem n.º %s.', v_cliente, NEW.ordem_trabalho_id)
        FROM utilizador u
        JOIN cargo c ON c.id = u.cargo_id
        WHERE c.designacao = 'Administrador' AND u.ativo;
    ELSE
        INSERT INTO notificacao(utilizador_id, ordem_trabalho_id, mensagem)
        SELECT u.id, NEW.ordem_trabalho_id,
               format('Nova mensagem do laboratório na ordem n.º %s.', NEW.ordem_trabalho_id)
        FROM utilizador u
        WHERE u.cliente_id = v_cliente_id AND u.ativo;
    END IF;

    RETURN NULL;
END;
$BODY$;

CREATE TRIGGER trg_comentario_notificar
    AFTER INSERT ON comentario
    FOR EACH ROW
    WHEN (NEW.ordem_trabalho_id IS NOT NULL)
    EXECUTE FUNCTION fn_trg_comentario_notificar();


-- ---------------------------------------------------------------------
-- T10. Avisar quem ficou com uma etapa
-- Quando alguém atribui uma etapa a outra pessoa (ex.: ao concluir a anterior, "atribuir a outro"),
-- essa pessoa recebe uma notificação. Quem assume a etapa para si não é avisado.
-- ---------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.fn_trg_etapa_trabalho_notificar_atribuicao()
RETURNS trigger
LANGUAGE 'plpgsql'
AS $BODY$
DECLARE
    v_ordem bigint;
BEGIN
    -- quem fez a alteração (pr_definir_utilizador); se foi o próprio, não há aviso
    IF NEW.responsavel_id = NULLIF(current_setting('app.utilizador_id', TRUE), '')::bigint THEN
        RETURN NULL;
    END IF;

    SELECT ordem_trabalho_id INTO v_ordem FROM trabalho WHERE id = NEW.trabalho_id;

    INSERT INTO notificacao(utilizador_id, ordem_trabalho_id, trabalho_id, mensagem)
    VALUES (NEW.responsavel_id, v_ordem, NEW.trabalho_id,
            format('Ficou com a etapa "%s" do trabalho n.º %s (ordem n.º %s).',
                   NEW.nome, NEW.trabalho_id, v_ordem));

    RETURN NULL;
END;
$BODY$;

CREATE TRIGGER trg_etapa_trabalho_notificar_atribuicao
    AFTER UPDATE OF responsavel_id ON etapa_trabalho
    FOR EACH ROW
    WHEN (NEW.responsavel_id IS NOT NULL AND NEW.responsavel_id IS DISTINCT FROM OLD.responsavel_id)
    EXECUTE FUNCTION fn_trg_etapa_trabalho_notificar_atribuicao();


-- #####################################################################
-- 06_dados_iniciais.sql
-- #####################################################################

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
            ('Coroa',                    v_unitaria),
            ('Ponte',                    v_unitaria),
            ('Guia Cirúrgico',           v_digital),
            ('Prótese Parcial Removível', v_removivel),
            ('Faceta',                   v_unitaria),
            ('Onlay / Inlay',            v_unitaria),
            ('Prótese Total',            v_removivel),
            ('Planeamento Digital DSD',  v_digital),
            ('Mock-up Digital',          v_digital)
        ) AS tipos(nome, etapas)
    LOOP
        -- se o tipo já existir, o UPDATE (que não muda nada) serve só para obter o id
        INSERT INTO tipo_trabalho (nome) VALUES (v_tipo.nome)
        ON CONFLICT (nome) DO UPDATE SET nome = EXCLUDED.nome
        RETURNING id INTO v_id;

        SELECT array_agg(e.id ORDER BY lista.ordem) INTO v_etapas
        FROM unnest(v_tipo.etapas) WITH ORDINALITY AS lista(nome, ordem)
        JOIN etapa e ON e.nome = lista.nome;

        CALL pr_definir_etapas_tipo_trabalho(v_id, v_etapas);
    END LOOP;
END;
$$;

COMMIT;
