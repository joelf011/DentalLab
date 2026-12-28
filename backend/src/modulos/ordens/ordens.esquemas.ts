import { paramId, resposta, respostaCriado, respostaId, respostasErro } from '../../comum/esquemas.ts';

// Esquemas das rotas das ordens de trabalho (as "encomendas" da clínica) (ver comum/esquemas.ts)

const etiqueta = ['Ordens'];

// Os 8 estados de uma ordem (tabela estado_ordem; são fixos)
const estadosOrdem = [
  'Em avaliação',
  'Rejeitado',
  'Por iniciar',
  'Em processamento',
  'Em espera',
  'Em prova',
  'Concluído',
  'Entregue',
];

const textoOuNulo = { type: ['string', 'null'] };
const dataOuNula = { type: ['string', 'null'], format: 'date' };
const momentoOuNulo = { type: ['string', 'null'], format: 'date-time' };

// A natureza é da encomenda (ordem): vale para todos os seus trabalhos
const natureza = {
  type: 'string',
  enum: ['FISICO', 'DIGITAL'],
  description: 'A encomenda é física ou digital (vale para todos os seus trabalhos).',
};

// Um trabalho de uma ordem (coluna trabalhos da vista vw_ordem_trabalho).
// Não tem as etapas de produção: são internas do laboratório (ver GET /trabalhos).
export const esquemaTrabalho = {
  $id: 'Trabalho',
  type: 'object',
  properties: {
    id: { type: 'integer' },
    tipo_trabalho: { type: 'string', examples: ['Coroa em zircónia'] },
    cor: textoOuNulo,
    dentes: { type: 'array', items: { type: 'integer' }, description: 'Numeração FDI.' },
  },
  required: ['id', 'tipo_trabalho', 'cor', 'dentes'],
};

// O estado resumido que a clínica vê (coluna estado_cliente)
const estadosCliente = ['Iniciar', 'Processamento', 'Concluído', 'Rejeitado'];

// Situação do prazo de entrega (coluna situacao_prazo); null quando não há prazo ou a ordem já acabou
export const situacoesPrazo = ['Atrasado', 'Urgente', 'Próximo', 'No prazo'];

// Uma ordem, tal como vem da vista vw_ordem_trabalho, com os seus trabalhos.
// Tem nome ($id), por isso regista-se no módulo (app.addSchema) e as rotas usam { $ref: 'Ordem#' }.
export const esquemaOrdem = {
  $id: 'Ordem',
  type: 'object',
  properties: {
    id: { type: 'integer' },
    cliente_id: { type: 'integer' },
    cliente: { type: 'string', description: 'Nome da clínica.' },
    criado_por: { type: 'string', description: 'Nome de quem criou a ordem.' },
    aceite_por: { ...textoOuNulo, description: 'Nome de quem a aceitou no laboratório.' },
    estado_ordem_id: { type: 'integer' },
    estado: { type: 'string', enum: estadosOrdem },
    nome_medico_responsavel: { type: 'string' },
    nome_paciente: textoOuNulo,
    sexo_paciente: { ...textoOuNulo, description: 'M ou F.' },
    idade_paciente: { type: ['integer', 'null'] },
    data_proxima_consulta: dataOuNula,
    observacoes: textoOuNulo,
    prazo_entrega: dataOuNula,
    data_criacao: { type: 'string', format: 'date-time' },
    data_aceitacao: momentoOuNulo,
    data_inicio: momentoOuNulo,
    data_conclusao: momentoOuNulo,
    data_entrega: momentoOuNulo,
    motivo_espera: textoOuNulo,
    motivo_rejeicao: textoOuNulo,
    referencia: { type: 'string', description: 'O número que se mostra.', examples: ['LCD-2026-0001'] },
    estado_cliente: {
      type: 'string',
      enum: estadosCliente,
      description: 'O estado resumido que a clínica vê (Iniciar: em avaliação ou por iniciar; Processamento: em processamento, em espera ou em prova).',
    },
    dias_para_prazo: { type: ['integer', 'null'], description: 'Dias até ao prazo de entrega (negativo: atrasada).' },
    situacao_prazo: {
      type: ['string', 'null'],
      enum: [...situacoesPrazo, null],
      description: 'Urgente: até 2 dias. Próximo: até 7 dias. null: sem prazo, ou a ordem já acabou.',
    },
    trabalhos: { type: 'array', items: { $ref: 'Trabalho#' } },
    natureza,
    etapas_concluidas: {
      type: 'integer',
      description: 'Etapas já concluídas, somando todos os trabalhos da ordem (o progresso que a clínica vê).',
    },
    etapas_total: { type: 'integer', description: 'Total de etapas de todos os trabalhos da ordem.' },
  },
  required: [
    'id', 'cliente_id', 'cliente', 'criado_por', 'aceite_por', 'estado_ordem_id', 'estado',
    'nome_medico_responsavel', 'nome_paciente', 'sexo_paciente', 'idade_paciente',
    'data_proxima_consulta', 'observacoes', 'prazo_entrega', 'data_criacao', 'data_aceitacao',
    'data_inicio', 'data_conclusao', 'data_entrega', 'motivo_espera', 'motivo_rejeicao',
    'referencia', 'estado_cliente', 'dias_para_prazo', 'situacao_prazo', 'trabalhos', 'natureza',
  ],
};

// Os dados do paciente e da ordem que se podem enviar (POST e PATCH)
const camposOrdem = {
  nome_medico_responsavel: { type: 'string', minLength: 1, maxLength: 150 },
  nome_paciente: { type: 'string', maxLength: 150 },
  sexo_paciente: { type: 'string', enum: ['M', 'F'] },
  idade_paciente: { type: 'integer', minimum: 0, maximum: 130 },
  data_proxima_consulta: {
    type: 'string',
    format: 'date',
    description: 'Na encomenda nova é obrigatória e tem de ser de hoje em diante (dia de Portugal).',
    examples: ['2026-12-15'],
  },
  observacoes: { type: 'string', description: 'Instruções clínicas.' },
  natureza,
};

// Os campos de um trabalho que se podem enviar
export const camposTrabalho = {
  cor: { type: 'string', maxLength: 10, examples: ['A2'] },
  dentes: {
    type: 'array',
    minItems: 1,
    items: { type: 'integer', minimum: 11, maximum: 85 },
    description: 'Numeração FDI (11 a 48; 51 a 85 nos dentes de leite).',
    examples: [[11, 12]],
  },
};

// GET /api/v1/ordens
export const listarOrdens = {
  tags: etiqueta,
  operationId: 'listarOrdens',
  summary: 'Listar as ordens de trabalho (encomendas)',
  description:
    'A clínica vê só as suas; o laboratório (Administrador e Colaborador) vê todas. As mais recentes primeiro, ' +
    'cada uma com os seus trabalhos.',
  querystring: {
    type: 'object',
    properties: {
      estado: { type: 'string', enum: estadosOrdem, description: 'Mostra só as ordens neste estado.' },
    },
    additionalProperties: false,
  },
  response: {
    200: resposta('As ordens.', { type: 'array', items: { $ref: 'Ordem#' } }),
    ...respostasErro(400, 401),
  },
};

// GET /api/v1/ordens/resumo
const numero = (descricao: string) => ({ type: 'integer', description: descricao });

export const resumoOrdens = {
  tags: etiqueta,
  operationId: 'resumoOrdens',
  summary: 'Números do painel do laboratório',
  description:
    'Quantas ordens há em cada situação, para os cartões do painel (Dashboard). Calculado na vista vw_resumo_ordens. ' +
    'Só o laboratório (Administrador e Colaborador).',
  response: {
    200: resposta('Os números do painel.', {
      type: 'object',
      properties: {
        por_receber: numero('Ordens "Em avaliação" (por aceitar).'),
        em_producao: numero('Ordens "Por iniciar", "Em processamento" ou "Em prova".'),
        em_espera: numero('Ordens "Em espera".'),
        concluidas_mes: numero('Ordens concluídas ou entregues neste mês.'),
        perto_prazo: numero('Ordens por acabar com o prazo nos próximos 3 dias.'),
        atrasadas: numero('Ordens por acabar com o prazo já passado.'),
      },
      required: ['por_receber', 'em_producao', 'em_espera', 'concluidas_mes', 'perto_prazo', 'atrasadas'],
    }),
    ...respostasErro(401, 403),
  },
};

// GET /api/v1/ordens/:id
export const obterOrdem = {
  tags: etiqueta,
  operationId: 'obterOrdem',
  summary: 'Mostrar uma ordem de trabalho',
  description: 'A clínica só vê as suas (as outras dão 404).',
  params: paramId,
  response: {
    200: resposta('A ordem, com os seus trabalhos.', { $ref: 'Ordem#' }),
    ...respostasErro(400, 401, 404),
  },
};

// POST /api/v1/ordens
export const criarOrdem = {
  tags: etiqueta,
  operationId: 'criarOrdem',
  summary: 'Criar uma encomenda (ordem com os seus trabalhos)',
  description:
    'A clínica cria para si; o Administrador indica o cliente_id. A ordem e os trabalhos são gravados de uma vez ' +
    '(se um trabalho tiver um erro, não fica nada gravado). A ordem começa "Em avaliação" e cada trabalho recebe ' +
    'as etapas do seu tipo. A natureza (FISICO ou DIGITAL) é obrigatória e é da encomenda: vale para todos os trabalhos. ' +
    'A data da próxima consulta também é obrigatória e não pode já ter passado.',
  body: {
    type: 'object',
    properties: {
      cliente_id: { type: 'integer', minimum: 1, description: 'Só o Administrador o indica.' },
      ...camposOrdem,
      trabalhos: {
        type: 'array',
        minItems: 1,
        items: {
          type: 'object',
          properties: {
            tipo_trabalho_id: { type: 'integer', minimum: 1 },
            ...camposTrabalho,
          },
          required: ['tipo_trabalho_id', 'dentes'],
          additionalProperties: false,
        },
      },
    },
    required: ['nome_medico_responsavel', 'natureza', 'data_proxima_consulta', 'trabalhos'],
    additionalProperties: false,
  },
  response: {
    201: respostaCriado,
    ...respostasErro(400, 401, 403),
  },
};

// PATCH /api/v1/ordens/:id
export const alterarOrdem = {
  tags: etiqueta,
  operationId: 'alterarOrdem',
  summary: 'Alterar os dados de uma ordem',
  description: 'Só o Administrador. Muda só os campos enviados. O estado muda-se com POST /ordens/:id/estado.',
  params: paramId,
  body: {
    type: 'object',
    properties: {
      ...camposOrdem,
      prazo_entrega: { type: 'string', format: 'date' },
    },
    minProperties: 1,
    additionalProperties: false,
  },
  response: {
    200: respostaId,
    ...respostasErro(400, 401, 403, 404),
  },
};

// POST /api/v1/ordens/:id/aceitar
export const aceitarOrdem = {
  tags: etiqueta,
  operationId: 'aceitarOrdem',
  summary: 'Aceitar uma ordem',
  description:
    'O laboratório (Administrador ou Colaborador) aceita uma ordem "Em avaliação", com o prazo de entrega. ' +
    'A ordem passa a "Por iniciar". Se já não estiver "Em avaliação", dá 409.',
  params: paramId,
  body: {
    type: 'object',
    properties: {
      prazo_entrega: { type: 'string', format: 'date', description: 'De hoje em diante.' },
    },
    required: ['prazo_entrega'],
    additionalProperties: false,
  },
  response: {
    200: respostaId,
    ...respostasErro(400, 401, 403, 404, 409),
  },
};

// POST /api/v1/ordens/:id/estado
export const mudarEstadoOrdem = {
  tags: etiqueta,
  operationId: 'mudarEstadoOrdem',
  summary: 'Mudar o estado de uma ordem',
  description:
    'O laboratório (Administrador ou Colaborador). "Em espera" e "Rejeitado" precisam de motivo. ' +
    'Só se aceitam as mudanças do pr_mudar_estado_ordem; as outras dão 409: ' +
    'Em avaliação → Rejeitado; Por iniciar → Em processamento ou Em espera; ' +
    'Em processamento → Em espera, Em prova ou Concluído; Em espera → Por iniciar ou Em processamento; ' +
    'Em prova → Em processamento; Concluído → Entregue. ' +
    'Aceitar é no POST /ordens/:id/aceitar; "Em processamento" e "Concluído" também mudam sozinhos quando as ' +
    'etapas começam e acabam.',
  params: paramId,
  body: {
    type: 'object',
    properties: {
      estado: {
        type: 'string',
        enum: ['Rejeitado', 'Por iniciar', 'Em processamento', 'Em espera', 'Em prova', 'Concluído', 'Entregue'],
      },
      motivo: { type: 'string', minLength: 1 },
    },
    required: ['estado'],
    additionalProperties: false,
  },
  response: {
    200: respostaId,
    ...respostasErro(400, 401, 403, 404, 409),
  },
};
