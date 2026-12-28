import type { FastifyInstance } from 'fastify';
import { exigirCargo, exigirLogin, podeVerOrdem, podeVerTrabalho } from '../../comum/acesso.ts';
import { apagarFicheiro } from '../../comum/armazenamento.ts';
import { bd, escreverComo } from '../../comum/bd.ts';
import { enviarErro } from '../../comum/erros.ts';
import {
  apagarComentario,
  criarComentarioOrdem,
  criarNotaTrabalho,
  esquemaComentario,
  listarComentariosOrdem,
  listarNotasTrabalho,
} from './comentarios.esquemas.ts';

// Rotas dos comentários. Um comentário pertence a uma ordem ou a um trabalho:
// - ordem: a conversa entre a clínica e o laboratório (a clínica vê);
// - trabalho: notas internas do laboratório (a clínica nunca vê).
// Ler: vista vw_comentario. Escrever: fn_comentario_crud.
// Os anexos de uma nota enviam-se primeiro (POST .../ficheiros) e os ids vão no corpo da nota ("ficheiros");
// ficam ligados à nota (ficheiro.comentario_id) e apagam-se com ela (DELETE /comentarios/:id).
// As regras dos dados estão em comentarios.esquemas.ts.

export async function rotasComentarios(app: FastifyInstance) {
  // Esquema com nome, usado pelas respostas
  app.addSchema(esquemaComentario);

  const laboratorio = exigirCargo('Administrador', 'Colaborador');

  // Lê um comentário acabado de criar (a resposta do POST)
  async function lerComentario(id: number) {
    const resultado = await bd.query('SELECT * FROM vw_comentario WHERE id = $1', [id]);
    return resultado.rows[0];
  }

  // GET /api/v1/ordens/1/comentarios: a conversa da ordem
  app.get('/ordens/:id/comentarios', { schema: listarComentariosOrdem, preHandler: exigirLogin }, async (request, reply) => {
    const { id } = request.params as { id: number };
    if (!(await podeVerOrdem(request.user, id))) {
      return enviarErro(reply, 404, 'A ordem de trabalho não existe.');
    }
    const resultado = await bd.query(
      'SELECT * FROM vw_comentario WHERE ordem_trabalho_id = $1 ORDER BY data_criacao',
      [id],
    );
    return resultado.rows;
  });

  // POST /api/v1/ordens/1/comentarios com { "conteudo": "...", "ficheiros": [ids dos anexos] }: escreve na conversa da ordem
  app.post('/ordens/:id/comentarios', { schema: criarComentarioOrdem, preHandler: exigirLogin }, async (request, reply) => {
    const { id } = request.params as { id: number };
    const { conteudo, ficheiros } = request.body as { conteudo: string; ficheiros?: number[] };
    if (!(await podeVerOrdem(request.user, id))) {
      return enviarErro(reply, 404, 'A ordem de trabalho não existe.');
    }
    const resultado = await escreverComo(
      request.user.id,
      `SELECT fn_comentario_crud('CREATE', NULL, p_ordem_trabalho_id => $1, p_utilizador_id => $2, p_conteudo => $3,
                                 p_ficheiros => $4::bigint[]) AS id`,
      [id, request.user.id, conteudo, ficheiros ?? null],
    );
    return reply.code(201).send(await lerComentario(resultado.rows[0].id));
  });

  // GET /api/v1/trabalhos/1/notas: as notas internas do trabalho
  app.get('/trabalhos/:id/notas', { schema: listarNotasTrabalho, preHandler: laboratorio }, async (request, reply) => {
    const { id } = request.params as { id: number };
    if (!(await podeVerTrabalho(request.user, id))) {
      return enviarErro(reply, 404, 'O trabalho não existe.');
    }
    const resultado = await bd.query('SELECT * FROM vw_comentario WHERE trabalho_id = $1 ORDER BY data_criacao', [id]);
    return resultado.rows;
  });

  // POST /api/v1/trabalhos/1/notas com { "conteudo": "...", "ficheiros": [ids dos anexos], "etapa_trabalho_id": 5 }:
  // escreve uma nota interna (os anexos e a etapa são opcionais)
  app.post('/trabalhos/:id/notas', { schema: criarNotaTrabalho, preHandler: laboratorio }, async (request, reply) => {
    const { id } = request.params as { id: number };
    const { conteudo, ficheiros, etapa_trabalho_id } = request.body as {
      conteudo: string;
      ficheiros?: number[];
      etapa_trabalho_id?: number;
    };
    if (!(await podeVerTrabalho(request.user, id))) {
      return enviarErro(reply, 404, 'O trabalho não existe.');
    }
    // Se a etapa não for do trabalho, a função responde 400
    const resultado = await escreverComo(
      request.user.id,
      `SELECT fn_comentario_crud('CREATE', NULL, p_trabalho_id => $1, p_utilizador_id => $2, p_conteudo => $3,
                                 p_ficheiros => $4::bigint[], p_etapa_trabalho_id => $5) AS id`,
      [id, request.user.id, conteudo, ficheiros ?? null, etapa_trabalho_id ?? null],
    );
    return reply.code(201).send(await lerComentario(resultado.rows[0].id));
  });

  // DELETE /api/v1/comentarios/1: apaga uma mensagem ou nota, e os seus anexos.
  // Pode apagar quem a escreveu, ou o Administrador. Responde 204.
  app.delete('/comentarios/:id', { schema: apagarComentario, preHandler: exigirLogin }, async (request, reply) => {
    const { id } = request.params as { id: number };
    const comentario = await lerComentario(id);
    // Quem pode ver: as mensagens da ordem, quem vê a ordem; as notas internas, só o laboratório.
    const podeVer =
      comentario &&
      (comentario.ordem_trabalho_id !== null
        ? await podeVerOrdem(request.user, comentario.ordem_trabalho_id)
        : request.user.cargo !== 'Cliente');
    if (!podeVer) {
      return enviarErro(reply, 404, 'A nota não existe.');
    }
    if (Number(comentario.utilizador_id) !== request.user.id && request.user.cargo !== 'Administrador') {
      return enviarErro(reply, 403, 'Só quem escreveu a nota, ou o Administrador, a pode apagar.');
    }
    // Os anexos, para depois tirar o conteúdo do armazenamento
    const anexos = await bd.query('SELECT localizacao FROM vw_ficheiro WHERE comentario_id = $1', [id]);
    await escreverComo(request.user.id, "SELECT fn_comentario_crud(p_operacao => 'DELETE', p_id => $1) AS id", [id]);
    for (const anexo of anexos.rows) {
      await apagarFicheiro(anexo.localizacao);
    }
    return reply.code(204).send();
  });
}
