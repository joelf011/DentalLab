import type { FastifyInstance } from 'fastify';
import { exigirCargo } from '../../comum/acesso.ts';
import { bd, escreverComo } from '../../comum/bd.ts';
import { enviarErro } from '../../comum/erros.ts';
import { alterarLaboratorio, esquemaLaboratorio, obterLaboratorio } from './laboratorio.esquemas.ts';

// Rotas dos dados do laboratório (nome, NIF, morada, contactos e apresentação). Há um só laboratório.
// Ler: vista vw_laboratorio.
// Escrever: função fn_atualizar_laboratorio.
// As regras dos dados estão em laboratorio.esquemas.ts.

// O que o Administrador envia (PATCH)
interface DadosLaboratorio {
  nome?: string;
  nif?: string;
  morada?: string;
  telefone?: string;
  email?: string;
  apresentacao?: string;
}

export async function rotasLaboratorio(app: FastifyInstance) {
  // Esquema com nome, usado pela resposta
  app.addSchema(esquemaLaboratorio);

  // GET /api/v1/laboratorio: os dados do laboratório. É pública (sem login): são dados da empresa,
  // que o site mostra no rodapé e nas páginas de privacidade, cookies e termos.
  app.get('/laboratorio', { schema: obterLaboratorio }, async (_request, reply) => {
    const resultado = await bd.query('SELECT * FROM vw_laboratorio');
    if (resultado.rows.length === 0) {
      return enviarErro(reply, 404, 'Os dados do laboratório não existem.');
    }
    return resultado.rows[0];
  });

  // PATCH /api/v1/laboratorio: o Administrador altera os dados (só os campos que vierem)
  app.patch(
    '/laboratorio',
    { schema: alterarLaboratorio, preHandler: exigirCargo('Administrador') },
    async (request) => {
      const dados = request.body as DadosLaboratorio;
      const resultado = await escreverComo(
        request.user.id,
        `SELECT fn_atualizar_laboratorio(
           p_nome         => $1,
           p_nif          => $2,
           p_morada       => $3,
           p_telefone     => $4,
           p_email        => $5,
           p_apresentacao => $6
         ) AS id`,
        [dados.nome, dados.nif, dados.morada, dados.telefone, dados.email, dados.apresentacao],
      );
      return resultado.rows[0];
    },
  );
}
