import { resposta, respostaId, respostasErro } from '../../comum/esquemas.ts';

// Esquemas das rotas do laboratório (ver comum/esquemas.ts)

const etiqueta = ['Laboratório'];

// Os dados do laboratório, tal como vêm da vista vw_laboratorio (há uma só linha).
// Tem nome ($id), por isso regista-se no módulo (app.addSchema) e a rota usa { $ref: 'Laboratorio#' }.
export const esquemaLaboratorio = {
  $id: 'Laboratorio',
  type: 'object',
  properties: {
    nome: { type: 'string', examples: ['Laboratório Catarina Domingos'] },
    nif: { type: ['string', 'null'], examples: ['123456789'] },
    morada: { type: ['string', 'null'] },
    telefone: { type: ['string', 'null'] },
    email: { type: ['string', 'null'] },
    apresentacao: { type: ['string', 'null'], description: 'Texto de apresentação do laboratório.' },
  },
  required: ['nome', 'nif', 'morada', 'telefone', 'email', 'apresentacao'],
};

// GET /api/v1/laboratorio
export const obterLaboratorio = {
  tags: etiqueta,
  operationId: 'obterLaboratorio',
  summary: 'Ver os dados do laboratório',
  description:
    'Pública (sem login): são dados da empresa. O site usa-os nas Configurações, no cabeçalho da folha ' +
    'impressa da ordem, no rodapé e nas páginas de privacidade, cookies e termos.',
  response: {
    200: resposta('Os dados do laboratório.', { $ref: 'Laboratorio#' }),
    ...respostasErro(404),
  },
};

// PATCH /api/v1/laboratorio
export const alterarLaboratorio = {
  tags: etiqueta,
  operationId: 'alterarLaboratorio',
  summary: 'Alterar os dados do laboratório',
  description: 'Só o Administrador. Muda só os campos enviados.',
  body: {
    type: 'object',
    properties: {
      nome: { type: 'string', minLength: 1, maxLength: 150 },
      nif: { type: 'string', pattern: '^[0-9]{9}$', description: '9 algarismos.' },
      morada: { type: 'string', maxLength: 255 },
      telefone: { type: 'string', maxLength: 20 },
      email: { type: 'string', format: 'email', maxLength: 254 },
      apresentacao: { type: 'string' },
    },
    minProperties: 1,
    additionalProperties: false,
  },
  response: {
    200: respostaId,
    ...respostasErro(400, 401, 403, 404),
  },
};
