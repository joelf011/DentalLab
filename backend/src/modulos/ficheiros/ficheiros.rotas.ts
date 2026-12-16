import fastifyMultipart from '@fastify/multipart';
import type { FastifyError, FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';
import { randomUUID } from 'node:crypto';
import { extname } from 'node:path';
import { type UtilizadorLogin, exigirCargo, exigirLogin, podeVerOrdem } from '../../comum/acesso.ts';
import { apagarFicheiro, guardarFicheiro, lerFicheiro } from '../../comum/armazenamento.ts';
import { bd, escreverComo } from '../../comum/bd.ts';
import { enviarErro } from '../../comum/erros.ts';
import { enviarCriado } from '../../comum/respostas.ts';
import { configuracao } from '../../configuracao.ts';
import {
  apagarFicheiroEsquema,
  descarregarFicheiro,
  enviarFicheiroOrdem,
  enviarFicheiroTrabalho,
  esquemaFicheiro,
  listarFicheirosOrdem,
  listarFicheirosTrabalho,
} from './ficheiros.esquemas.ts';

// Rotas dos ficheiros (STL, fotografias, documentos). Um ficheiro pertence a uma ordem ou a um trabalho:
// - ordem: a clínica vê-o (ex.: os STL e as fotografias que envia com a encomenda);
// - trabalho: interno do laboratório (ex.: fotografias da produção).
// O ficheiro fica guardado no Supabase Storage ou numa pasta do PC (comum/armazenamento.ts), com um nome aleatório;
// a BD guarda o nome original e o nome com que ficou guardado (localizacao). Ler: vista vw_ficheiro. Escrever: fn_ficheiro_crud.

// Extensões aceites, e o tipo de conteúdo com que cada uma é descarregada
const tiposConteudo: Record<string, string> = {
  '.stl': 'model/stl',
  '.zip': 'application/zip',
  '.ply': 'application/octet-stream',
  '.obj': 'model/obj',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.heic': 'image/heic',
  '.webp': 'image/webp',
  '.pdf': 'application/pdf',
};

// Recebe o ficheiro do pedido, guarda-o e regista-o na BD (na ordem OU no trabalho).
// Se o registo na BD falhar, apaga o ficheiro, para não ficarem ficheiros perdidos.
async function receberFicheiro(
  request: FastifyRequest,
  reply: FastifyReply,
  associacao: { ordemId?: number; trabalhoId?: number },
) {
  const { tipo } = request.query as { tipo: string };
  const parte = await request.file();
  if (!parte || parte.fieldname !== 'ficheiro') {
    return enviarErro(reply, 400, 'Envie o ficheiro no campo "ficheiro" (multipart/form-data).');
  }
  const extensao = extname(parte.filename).toLowerCase();
  if (!(extensao in tiposConteudo)) {
    parte.file.resume(); // descarta o que falta receber
    return enviarErro(reply, 400, 'Este tipo de ficheiro não é aceite.', [
      { campo: 'ficheiro', problema: `Extensões aceites: ${Object.keys(tiposConteudo).join(', ')}.` },
    ]);
  }

  // Recebe o ficheiro todo (até 50 MB). Se passar dos 50 MB, o plugin para e dá o erro FST_REQ_FILE_TOO_LARGE.
  let conteudo: Buffer;
  try {
    conteudo = await parte.toBuffer();
  } catch (erro) {
    if ((erro as FastifyError).code === 'FST_REQ_FILE_TOO_LARGE') {
      return enviarErro(reply, 413, 'O ficheiro é demasiado grande (máximo 50 MB).');
    }
    throw erro;
  }

  // Nome aleatório: dois ficheiros com o mesmo nome não se substituem,
  // e o nome enviado (que pode ter "../") nunca é usado para guardar.
  const nomeGuardado = `${randomUUID()}${extensao}`;
  await guardarFicheiro(nomeGuardado, conteudo, tiposConteudo[extensao]);

  try {
    const tipoFicheiro = await bd.query('SELECT id FROM vw_tipo_ficheiro WHERE designacao = $1', [tipo]);
    const resultado = await escreverComo(
      request.user.id,
      `SELECT fn_ficheiro_crud(
         p_operacao          => 'CREATE',
         p_id                => NULL,
         p_tipo_ficheiro_id  => $1,
         p_ordem_trabalho_id => $2,
         p_trabalho_id       => $3,
         p_carregado_por     => $4,
         p_nome              => $5,
         p_localizacao       => $6
       ) AS id`,
      [
        tipoFicheiro.rows[0].id,
        associacao.ordemId ?? null,
        associacao.trabalhoId ?? null,
        request.user.id,
        parte.filename.slice(0, 255),
        nomeGuardado,
      ],
    );
    return enviarCriado(reply, 'ficheiros', resultado.rows[0].id);
  } catch (erro) {
    await apagarFicheiro(nomeGuardado);
    throw erro;
  }
}

// Pode descarregar? Ficheiros da ordem: quem pode ver a ordem. Ficheiros de trabalho: só o laboratório.
async function podeDescarregar(utilizador: UtilizadorLogin, ficheiro: { ordem_trabalho_id: number | null }) {
  if (ficheiro.ordem_trabalho_id !== null) {
    return podeVerOrdem(utilizador, ficheiro.ordem_trabalho_id);
  }
  return utilizador.cargo !== 'Cliente';
}

export async function rotasFicheiros(app: FastifyInstance) {
  // Lê os pedidos multipart/form-data (os ficheiros), só neste módulo: um ficheiro de cada vez, até 50 MB
  app.register(fastifyMultipart, { limits: { files: 1, fileSize: configuracao.ficheiros.tamanhoMaximo } });

  // Esquema com nome, usado pelas respostas das listas
  app.addSchema(esquemaFicheiro);

  const laboratorio = exigirCargo('Administrador', 'Colaborador');

  // POST /api/v1/ordens/1/ficheiros?tipo=STL: envia um ficheiro para a ordem (a clínica vê-o)
  app.post('/ordens/:id/ficheiros', { schema: enviarFicheiroOrdem, preHandler: exigirLogin }, async (request, reply) => {
    const { id } = request.params as { id: number };
    if (!(await podeVerOrdem(request.user, id))) {
      return enviarErro(reply, 404, 'A ordem de trabalho não existe.');
    }
    return receberFicheiro(request, reply, { ordemId: id });
  });

  // POST /api/v1/trabalhos/1/ficheiros?tipo=Fotografia: envia um ficheiro interno do laboratório
  app.post('/trabalhos/:id/ficheiros', { schema: enviarFicheiroTrabalho, preHandler: laboratorio }, async (request, reply) => {
    const { id } = request.params as { id: number };
    // Se o trabalho não existir, a fn_ficheiro_crud responde 404 (e o ficheiro gravado é apagado)
    return receberFicheiro(request, reply, { trabalhoId: id });
  });

  // GET /api/v1/ordens/1/ficheiros: os ficheiros da ordem
  app.get('/ordens/:id/ficheiros', { schema: listarFicheirosOrdem, preHandler: exigirLogin }, async (request, reply) => {
    const { id } = request.params as { id: number };
    if (!(await podeVerOrdem(request.user, id))) {
      return enviarErro(reply, 404, 'A ordem de trabalho não existe.');
    }
    const resultado = await bd.query('SELECT * FROM vw_ficheiro WHERE ordem_trabalho_id = $1 ORDER BY data_carregamento', [id]);
    return resultado.rows;
  });

  // GET /api/v1/trabalhos/1/ficheiros: os ficheiros internos do trabalho
  app.get('/trabalhos/:id/ficheiros', { schema: listarFicheirosTrabalho, preHandler: laboratorio }, async (request, reply) => {
    const { id } = request.params as { id: number };
    const trabalho = await bd.query('SELECT id FROM vw_trabalho WHERE id = $1', [id]);
    if (trabalho.rows.length === 0) {
      return enviarErro(reply, 404, 'O trabalho não existe.');
    }
    const resultado = await bd.query('SELECT * FROM vw_ficheiro WHERE trabalho_id = $1 ORDER BY data_carregamento', [id]);
    return resultado.rows;
  });

  // GET /api/v1/ficheiros/1: descarrega o ficheiro, com o nome original
  app.get('/ficheiros/:id', { schema: descarregarFicheiro, preHandler: exigirLogin }, async (request, reply) => {
    const { id } = request.params as { id: number };
    const resultado = await bd.query('SELECT * FROM vw_ficheiro WHERE id = $1', [id]);
    const ficheiro = resultado.rows[0];
    // Ficheiro que não existe, ou que quem pede não pode ver: 404 nos dois casos.
    if (!ficheiro || !(await podeDescarregar(request.user, ficheiro))) {
      return enviarErro(reply, 404, 'O ficheiro não existe.');
    }
    const conteudo = await lerFicheiro(ficheiro.localizacao);
    if (conteudo === null) {
      return enviarErro(reply, 404, 'O ficheiro já não está no servidor.');
    }
    const extensao = extname(ficheiro.localizacao).toLowerCase();
    reply.header('Content-Type', tiposConteudo[extensao] ?? 'application/octet-stream');
    // attachment: o navegador descarrega (com o nome original) em vez de o abrir
    reply.header('Content-Disposition', `attachment; filename*=UTF-8''${encodeURIComponent(ficheiro.nome)}`);
    return reply.send(conteudo);
  });

  // DELETE /api/v1/ficheiros/1: apaga um ficheiro (por exemplo, um anexo enviado por engano).
  // Pode apagar quem o enviou, ou o Administrador. Na BD fica marcado como eliminado (eliminado_em)
  // e deixa de aparecer; o conteúdo sai do armazenamento. Responde 204.
  // O anexo de uma nota não se apaga aqui (409): apaga-se com a nota (DELETE /comentarios/:id).
  app.delete('/ficheiros/:id', { schema: apagarFicheiroEsquema, preHandler: exigirLogin }, async (request, reply) => {
    const { id } = request.params as { id: number };
    const resultado = await bd.query('SELECT * FROM vw_ficheiro WHERE id = $1', [id]);
    const ficheiro = resultado.rows[0];
    // Ficheiro que não existe, ou que quem pede nem pode ver: 404 nos dois casos.
    if (!ficheiro || !(await podeDescarregar(request.user, ficheiro))) {
      return enviarErro(reply, 404, 'O ficheiro não existe.');
    }
    if (Number(ficheiro.carregado_por_id) !== request.user.id && request.user.cargo !== 'Administrador') {
      return enviarErro(reply, 403, 'Só quem enviou o ficheiro, ou o Administrador, o pode apagar.');
    }
    if (ficheiro.comentario_id !== null) {
      return enviarErro(reply, 409, 'Este ficheiro é anexo de uma nota: apaga-se com a nota, na aba Notas.');
    }
    await escreverComo(request.user.id, "SELECT fn_ficheiro_crud(p_operacao => 'DELETE', p_id => $1) AS id", [id]);
    await apagarFicheiro(ficheiro.localizacao);
    return reply.code(204).send();
  });
}
