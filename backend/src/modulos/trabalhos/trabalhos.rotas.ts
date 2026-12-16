import type { FastifyInstance } from 'fastify';
import { ESTADOS_SO_ADMINISTRADOR, exigirCargo, podeVerTrabalho } from '../../comum/acesso.ts';
import { bd, escreverComo } from '../../comum/bd.ts';
import { enviarErro } from '../../comum/erros.ts';
import {
  alterarTrabalho,
  assumirEtapa,
  concluirEtapa,
  esquemaEtapaTrabalho,
  esquemaTrabalhoEmProducao,
  listarTrabalhos,
  obterTrabalho,
  reabrirTrabalho,
} from './trabalhos.esquemas.ts';

// Rotas dos trabalhos e da sua produção (cada trabalho pertence a uma ordem: ex.: a coroa de um paciente).
// Os trabalhos criam-se com a encomenda (POST /ordens), e cada um recebe as etapas do seu tipo.
// Ler: vista vw_trabalho_producao (cada trabalho já traz os dados da ordem e as etapas) e vw_etapa_trabalho.
// Escrever: fn_trabalho_crud, pr_iniciar_etapa (assumir), pr_concluir_etapa (concluir, atribuir a seguinte e prova)
// e pr_reabrir_trabalho (reabrir um trabalho concluído).
// Tudo isto é do laboratório: a clínica nunca vê as etapas de produção.
// As regras dos dados estão em trabalhos.esquemas.ts.

// O que o Administrador pode mudar num trabalho
interface DadosTrabalho {
  cor?: string;
  dentes?: number[];
}

// O que se envia ao reabrir um trabalho
interface DadosReabertura {
  motivo: string;
  prazo_entrega: string; // 2026-12-20
  etapas: number[]; // ids das etapas a repetir
}

// O que se envia ao concluir uma etapa
interface DadosConclusao {
  atribuicao: 'livre' | 'eu' | 'outro';
  colaborador_id?: number;
  destino: 'avancar' | 'prova';
  nota?: string;
}

// Uma etapa de um trabalho e o seu responsável (para assumir)
async function obterEtapa(id: number) {
  const resultado = await bd.query('SELECT id, responsavel_id FROM vw_etapa_trabalho WHERE id = $1', [id]);
  return resultado.rows[0];
}

export async function rotasTrabalhos(app: FastifyInstance) {
  // Esquemas com nome, usados pelas respostas das leituras
  app.addSchema(esquemaEtapaTrabalho);
  app.addSchema(esquemaTrabalhoEmProducao);

  const laboratorio = exigirCargo('Administrador', 'Colaborador');

  // GET /api/v1/trabalhos: os trabalhos, com as etapas (os de prazo mais próximo primeiro)
  // GET /api/v1/trabalhos?abertos=true: só os das ordens que ainda não acabaram
  // O Colaborador não vê os das ordens "Em avaliação" nem "Rejeitado" ($2: os estados que ficam de fora).
  app.get('/trabalhos', { schema: listarTrabalhos, preHandler: laboratorio }, async (request) => {
    const { abertos } = request.query as { abertos?: boolean };
    const resultado = await bd.query(
      `SELECT * FROM vw_trabalho_producao
       WHERE (NOT $1 OR ordem_aberta)
         AND NOT (estado_ordem = ANY($2::text[]))
       ORDER BY prazo_entrega NULLS LAST, id`,
      [abertos === true, request.user.cargo === 'Colaborador' ? ESTADOS_SO_ADMINISTRADOR : []],
    );
    return resultado.rows;
  });

  // GET /api/v1/trabalhos/1: um trabalho, com as etapas (404 se o Colaborador não o puder ver)
  app.get('/trabalhos/:id', { schema: obterTrabalho, preHandler: laboratorio }, async (request, reply) => {
    const { id } = request.params as { id: number };
    if (!(await podeVerTrabalho(request.user, id))) {
      return enviarErro(reply, 404, 'O trabalho não existe.');
    }
    const resultado = await bd.query('SELECT * FROM vw_trabalho_producao WHERE id = $1', [id]);
    return resultado.rows[0];
  });

  // PATCH /api/v1/trabalhos/1: o Administrador altera um trabalho (só os campos que vierem)
  app.patch('/trabalhos/:id', { schema: alterarTrabalho, preHandler: exigirCargo('Administrador') }, async (request) => {
    const { id } = request.params as { id: number };
    const dados = request.body as DadosTrabalho;
    const resultado = await escreverComo(
      request.user.id,
      `SELECT fn_trabalho_crud(
         p_operacao => 'UPDATE',
         p_id       => $1,
         p_cor      => $2,
         p_dentes   => $3
       ) AS id`,
      [id, dados.cor, dados.dentes],
    );
    return resultado.rows[0];
  });

  // POST /api/v1/etapas-trabalho/1/assumir: quem pede fica responsável e a etapa começa
  app.post('/etapas-trabalho/:id/assumir', { schema: assumirEtapa, preHandler: laboratorio }, async (request, reply) => {
    const { id } = request.params as { id: number };
    const etapa = await obterEtapa(id);
    if (!etapa) {
      return enviarErro(reply, 404, 'A etapa não existe.');
    }
    // Uma etapa atribuída a outra pessoa fica reservada para ela (o Administrador pode sempre).
    const deOutro = etapa.responsavel_id !== null && etapa.responsavel_id !== request.user.id;
    if (deOutro && request.user.cargo !== 'Administrador') {
      return enviarErro(reply, 409, 'Esta etapa está atribuída a outra pessoa.');
    }
    // A BD confirma o resto: etapa anterior concluída, etapa ainda por começar, ordem em produção.
    await escreverComo(request.user.id, 'CALL pr_iniciar_etapa($1, $2)', [id, request.user.id]);
    return { id };
  });

  // POST /api/v1/etapas-trabalho/1/concluir com { "atribuicao": "livre", "destino": "avancar" }
  // Tudo é feito pelo pr_concluir_etapa, numa só transação:
  // - só quem assumiu a etapa, ou um Administrador, a pode concluir (senão, 403);
  // - conclui a etapa e, se a atribuição não for "livre", dá a etapa seguinte a quem foi escolhido
  //   (com "eu" e "avancar", a etapa seguinte fica logo iniciada por quem concluiu);
  // - com "destino": "prova", a ordem passa a "Em prova";
  // - a "nota" (opcional) fica como nota interna do trabalho, ligada à etapa concluída (nota de transição).
  // Se a etapa não existir, o procedimento responde 404; se já estiver concluída ou ainda não tiver começado, 409.
  app.post('/etapas-trabalho/:id/concluir', { schema: concluirEtapa, preHandler: laboratorio }, async (request) => {
    const { id } = request.params as { id: number };
    const dados = request.body as DadosConclusao;
    await escreverComo(request.user.id, 'CALL pr_concluir_etapa($1, $2, $3, $4, $5, $6)', [
      id,
      request.user.id,
      dados.atribuicao,
      dados.colaborador_id ?? null,
      dados.destino,
      dados.nota ?? null,
    ]);
    return { id };
  });

  // POST /api/v1/trabalhos/1/reabrir com { "motivo": "...", "prazo_entrega": "2026-12-20", "etapas": [3, 4] }
  // Tudo é feito pelo pr_reabrir_trabalho, numa só transação: a ordem volta a "Em processamento" com o prazo novo,
  // as etapas indicadas repetem-se (etapas novas no fim do trabalho) e o motivo fica como nota interna.
  // Se o trabalho não existir, 404; se a ordem não estiver "Concluído" ou "Entregue", 409.
  // Só o Administrador reabre trabalhos.
  app.post('/trabalhos/:id/reabrir', { schema: reabrirTrabalho, preHandler: exigirCargo('Administrador') }, async (request) => {
    const { id } = request.params as { id: number };
    const dados = request.body as DadosReabertura;
    await escreverComo(request.user.id, 'CALL pr_reabrir_trabalho($1, $2, $3, $4, $5)', [
      id,
      request.user.id,
      dados.motivo,
      dados.prazo_entrega,
      dados.etapas,
    ]);
    return { id };
  });
}
