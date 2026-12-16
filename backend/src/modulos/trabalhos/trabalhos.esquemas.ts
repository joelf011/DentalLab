import { paramId, resposta, respostaId, respostasErro } from '../../comum/esquemas.ts';
import { camposTrabalho, situacoesPrazo } from '../ordens/ordens.esquemas.ts';

// Esquemas das rotas dos trabalhos e da sua produção (ver comum/esquemas.ts)

const etiqueta = ['Trabalhos'];

const textoOuNulo = { type: ['string', 'null'] };
const dataOuNula = { type: ['string', 'null'], format: 'date' };
const momentoOuNulo = { type: ['string', 'null'], format: 'date-time' };

// Uma etapa da produção de um trabalho, tal como vem da vista vw_etapa_trabalho.
// Tem nome ($id), por isso regista-se no módulo (app.addSchema) e as rotas usam { $ref: 'EtapaTrabalho#' }.
export const esquemaEtapaTrabalho = {
  $id: 'EtapaTrabalho',
  type: 'object',
  properties: {
    id: { type: 'integer' },
    trabalho_id: { type: 'integer' },
    nome: { type: 'string' },
    ordem: { type: 'integer', description: 'Posição na sequência: 1, 2, 3...' },
    responsavel_id: { type: ['integer', 'null'] },
    responsavel: { ...textoOuNulo, description: 'Nome de quem assumiu a etapa (ou a quem foi atribuída).' },
    data_inicio: momentoOuNulo,
    data_conclusao: momentoOuNulo,
    estado: { type: 'string', enum: ['Por iniciar', 'Em curso', 'Concluída'] },
    ordem_trabalho_id: { type: 'integer' },
  },
  required: [
    'id', 'trabalho_id', 'nome', 'ordem', 'responsavel_id', 'responsavel', 'data_inicio', 'data_conclusao', 'estado',
    'ordem_trabalho_id',
  ],
};

// Um trabalho como o laboratório o vê (vista vw_trabalho_producao): o trabalho, dados da sua ordem e as etapas, pela ordem.
export const esquemaTrabalhoEmProducao = {
  $id: 'TrabalhoEmProducao',
  type: 'object',
  properties: {
    id: { type: 'integer' },
    ordem_trabalho_id: { type: 'integer' },
    tipo_trabalho: { type: 'string' },
    natureza: { type: 'string', enum: ['FISICO', 'DIGITAL'], description: 'A natureza da sua ordem (encomenda).' },
    cor: textoOuNulo,
    dentes: { type: 'array', items: { type: 'integer' } },
    etapa_atual: { ...textoOuNulo, description: 'Primeira etapa por concluir (null quando acabaram todas).' },
    cliente: { type: 'string', description: 'Nome da clínica.' },
    nome_paciente: textoOuNulo,
    estado_ordem: { type: 'string' },
    prazo_entrega: dataOuNula,
    // Mais dados da ordem, para os ecrãs do laboratório não terem de a pedir à parte
    cliente_id: { type: 'integer' },
    nome_medico_responsavel: { type: 'string' },
    sexo_paciente: { ...textoOuNulo, description: 'M ou F.' },
    idade_paciente: { type: ['integer', 'null'] },
    data_proxima_consulta: dataOuNula,
    observacoes: { ...textoOuNulo, description: 'Instruções clínicas da ordem.' },
    criado_por: { type: 'string', description: 'Nome de quem criou a ordem.' },
    data_criacao: { type: 'string', format: 'date-time', description: 'Quando a ordem foi criada.' },
    referencia: { type: 'string', description: 'O número da ordem que se mostra.', examples: ['LCD-2026-0001'] },
    dias_para_prazo: { type: ['integer', 'null'], description: 'Dias até ao prazo de entrega (negativo: atrasada).' },
    situacao_prazo: {
      type: ['string', 'null'],
      enum: [...situacoesPrazo, null],
      description: 'Urgente: até 2 dias. Próximo: até 7 dias. null: sem prazo, ou a ordem já acabou.',
    },
    ordem_aberta: { type: 'boolean', description: 'false: a ordem já acabou (Concluído, Entregue ou Rejeitado).' },
    responsavel_atual_id: { type: ['integer', 'null'], description: 'Quem tem a etapa atual (null: ninguém, está disponível).' },
    responsavel_atual: textoOuNulo,
    etapas: { type: 'array', items: { $ref: 'EtapaTrabalho#' } },
  },
  required: [
    'id', 'ordem_trabalho_id', 'tipo_trabalho', 'natureza', 'cor', 'dentes', 'etapa_atual',
    'cliente', 'nome_paciente', 'estado_ordem', 'prazo_entrega',
    'cliente_id', 'nome_medico_responsavel', 'sexo_paciente', 'idade_paciente', 'data_proxima_consulta',
    'observacoes', 'criado_por', 'data_criacao', 'referencia', 'dias_para_prazo', 'situacao_prazo',
    'ordem_aberta', 'responsavel_atual_id', 'responsavel_atual', 'etapas',
  ],
};

// GET /api/v1/trabalhos
export const listarTrabalhos = {
  tags: etiqueta,
  operationId: 'listarTrabalhos',
  summary: 'Listar os trabalhos, com as etapas de produção',
  description:
    'O laboratório (Administrador e Colaborador). Os de prazo mais próximo primeiro. ' +
    'Com ?abertos=true, só os das ordens que ainda não acabaram (sem Concluído, Entregue e Rejeitado). ' +
    'Disponíveis, os meus e prazos filtram-se a partir daqui.',
  querystring: {
    type: 'object',
    properties: {
      abertos: { type: 'boolean', description: 'true: só os trabalhos de ordens por acabar.' },
    },
    additionalProperties: false,
  },
  response: {
    200: resposta('Os trabalhos.', { type: 'array', items: { $ref: 'TrabalhoEmProducao#' } }),
    ...respostasErro(400, 401, 403),
  },
};

// GET /api/v1/trabalhos/:id
export const obterTrabalho = {
  tags: etiqueta,
  operationId: 'obterTrabalho',
  summary: 'Mostrar um trabalho, com as etapas de produção',
  description: 'O laboratório (Administrador e Colaborador).',
  params: paramId,
  response: {
    200: resposta('O trabalho.', { $ref: 'TrabalhoEmProducao#' }),
    ...respostasErro(400, 401, 403, 404),
  },
};

// PATCH /api/v1/trabalhos/:id
export const alterarTrabalho = {
  tags: etiqueta,
  operationId: 'alterarTrabalho',
  summary: 'Alterar um trabalho',
  description:
    'Só o Administrador. Muda só os campos enviados; "dentes" substitui a lista toda. ' +
    'O tipo de trabalho não muda (as etapas já foram copiadas dele). ' +
    'A natureza é da encomenda: muda-se com PATCH /ordens/:id.',
  params: paramId,
  body: {
    type: 'object',
    properties: camposTrabalho,
    minProperties: 1,
    additionalProperties: false,
  },
  response: {
    200: respostaId,
    ...respostasErro(400, 401, 403, 404),
  },
};

// POST /api/v1/etapas-trabalho/:id/assumir
export const assumirEtapa = {
  tags: etiqueta,
  operationId: 'assumirEtapa',
  summary: 'Assumir uma etapa (e começá-la)',
  description:
    'O laboratório. Quem assume fica responsável e a etapa começa agora. Uma etapa atribuída a outra pessoa ' +
    'só pode ser assumida por ela ou pelo Administrador (senão, 409). Também dá 409 se a etapa anterior ainda ' +
    'não acabou, se esta já começou, se a ordem não está em produção, ou se quem pede está marcado como ausente.',
  params: paramId,
  response: {
    200: respostaId,
    ...respostasErro(400, 401, 403, 404, 409),
  },
};

// POST /api/v1/etapas-trabalho/:id/concluir
export const concluirEtapa = {
  tags: etiqueta,
  operationId: 'concluirEtapa',
  summary: 'Concluir uma etapa',
  description:
    'Só quem a assumiu, ou o Administrador. Escolhe quem fica com a etapa seguinte (ninguém, eu ou outro ' +
    'colaborador) e se o trabalho avança ou vai para prova na clínica (a ordem passa a "Em prova"). ' +
    'Com "eu" e "avancar", a etapa seguinte fica logo iniciada por quem concluiu. ' +
    'A "nota" (opcional) fica como nota interna do trabalho, ligada à etapa concluída (nota de transição). ' +
    'Quem está marcado como ausente não pode ficar com a etapa seguinte (409). ' +
    'Para pôr a ordem em espera usa-se POST /ordens/:id/estado.',
  params: paramId,
  body: {
    type: 'object',
    properties: {
      atribuicao: {
        type: 'string',
        enum: ['livre', 'eu', 'outro'],
        description: 'Quem fica com a etapa seguinte: ninguém (fica disponível), eu, ou outro colaborador.',
      },
      colaborador_id: { type: 'integer', minimum: 1, description: 'Só com "atribuicao": "outro" (ver GET /colaboradores).' },
      destino: {
        type: 'string',
        enum: ['avancar', 'prova'],
        description: 'avancar: segue a produção. prova: a ordem passa a "Em prova" (prova clínica).',
      },
      nota: {
        type: 'string',
        maxLength: 5000,
        description: 'Nota de transição para quem fizer a etapa seguinte (opcional; só o laboratório a vê).',
      },
    },
    required: ['atribuicao', 'destino'],
    additionalProperties: false,
  },
  response: {
    200: respostaId,
    ...respostasErro(400, 401, 403, 404, 409),
  },
};

// POST /api/v1/trabalhos/:id/reabrir
export const reabrirTrabalho = {
  tags: etiqueta,
  operationId: 'reabrirTrabalho',
  summary: 'Reabrir um trabalho concluído',
  description:
    'O laboratório (Administrador ou Colaborador). Só trabalhos de ordens "Concluído" ou "Entregue" (senão, 409). ' +
    'Tudo numa só transação (pr_reabrir_trabalho): a ordem volta a "Em processamento" com o prazo novo; cada etapa ' +
    'indicada repete-se (fica uma etapa nova no fim do trabalho, por iniciar); o motivo fica como nota interna do ' +
    'trabalho. Quando as etapas novas acabarem, a ordem volta sozinha a "Concluído".',
  params: paramId,
  body: {
    type: 'object',
    properties: {
      motivo: { type: 'string', minLength: 1, maxLength: 1000, examples: ['A clínica devolveu: a cor não corresponde.'] },
      prazo_entrega: { type: 'string', format: 'date', description: 'O prazo novo, de hoje em diante.' },
      etapas: {
        type: 'array',
        minItems: 1,
        uniqueItems: true,
        items: { type: 'integer', minimum: 1 },
        description: 'Os ids das etapas deste trabalho a repetir (ver "etapas" em GET /trabalhos/:id), pela ordem em que se repetem.',
      },
    },
    required: ['motivo', 'prazo_entrega', 'etapas'],
    additionalProperties: false,
  },
  response: {
    200: respostaId,
    ...respostasErro(400, 401, 403, 404, 409),
  },
};
