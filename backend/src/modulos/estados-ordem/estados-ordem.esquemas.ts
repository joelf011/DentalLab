import { resposta, respostasErro } from '../../comum/esquemas.ts';

// Esquemas das rotas dos estados de uma ordem (ver comum/esquemas.ts)

// Um estado, tal como vem da vista vw_estado_ordem.
// Tem nome ($id), por isso regista-se no módulo (app.addSchema) e as rotas usam { $ref: 'EstadoOrdem#' }.
export const esquemaEstadoOrdem = {
  $id: 'EstadoOrdem',
  type: 'object',
  properties: {
    id: { type: 'integer' },
    designacao: { type: 'string', examples: ['Em processamento'] },
  },
  required: ['id', 'designacao'],
};

// GET /api/v1/estados-ordem
export const listarEstadosOrdem = {
  tags: ['Ordens'],
  operationId: 'listarEstadosOrdem',
  summary: 'Listar os estados de uma ordem',
  description:
    'Qualquer pessoa com login. Os 8 estados são fixos e vêm pela ordem do processo: Em avaliação, Rejeitado, ' +
    'Por iniciar, Em processamento, Em espera, Em prova, Concluído e Entregue. ' +
    'A clínica vê-os resumidos (campo estado_cliente das ordens).',
  response: {
    200: resposta('Os estados, pela ordem do processo.', { type: 'array', items: { $ref: 'EstadoOrdem#' } }),
    ...respostasErro(401),
  },
};
