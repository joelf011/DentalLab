import type { FastifyInstance } from 'fastify';
import { exigirLogin } from '../../comum/acesso.ts';
import { bd } from '../../comum/bd.ts';
import { esquemaEstadoOrdem, listarEstadosOrdem } from './estados-ordem.esquemas.ts';

// Rotas dos estados de uma ordem de trabalho: Em avaliação, Rejeitado, Por iniciar, Em processamento,
// Em espera, Em prova, Concluído e Entregue.
// Os estados são fixos: a API só os lista (vista vw_estado_ordem). Os procedimentos e os triggers da BD
// dependem destes nomes (ex.: pr_mudar_estado_ordem, trg_ordem_trabalho_datas), por isso não se criam nem
// mudam pela API: se um dia mudarem, muda-se nos dados iniciais da BD (06_dados_iniciais.sql).

export async function rotasEstadosOrdem(app: FastifyInstance) {
  // Esquema com nome, usado pela resposta da lista
  app.addSchema(esquemaEstadoOrdem);

  // GET /api/v1/estados-ordem: lista os estados, pela ordem do processo
  // Serve, por exemplo, para os filtros por estado no site.
  app.get('/estados-ordem', { schema: listarEstadosOrdem, preHandler: exigirLogin }, async () => {
    const resultado = await bd.query('SELECT * FROM vw_estado_ordem ORDER BY id');
    return resultado.rows;
  });
}
