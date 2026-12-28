import type { FastifyInstance } from 'fastify';
import { ESTADOS_SO_ADMINISTRADOR, colaboradorVeEstado, exigirCargo, exigirLogin, podeVerOrdem } from '../../comum/acesso.ts';
import { bd, escreverComo } from '../../comum/bd.ts';
import { enviarErro } from '../../comum/erros.ts';
import { enviarCriado } from '../../comum/respostas.ts';
import {
  aceitarOrdem,
  alterarOrdem,
  criarOrdem,
  esquemaOrdem,
  esquemaTrabalho,
  listarOrdens,
  mudarEstadoOrdem,
  obterOrdem,
  resumoOrdens,
} from './ordens.esquemas.ts';

// Rotas das ordens de trabalho: as "encomendas" que a clínica envia ao laboratório.
// Uma ordem é um paciente com um ou mais trabalhos (ex.: uma coroa e uma ponte).
// Ler: vista vw_ordem_trabalho (cada ordem já traz os seus trabalhos, sem as etapas de produção) e vw_resumo_ordens (painel).
// Escrever: fn_criar_encomenda (ordem nova com os trabalhos), fn_ordem_trabalho_crud, fn_trabalho_crud,
// pr_aceitar_ordem e pr_mudar_estado_ordem.
// A clínica só vê as suas ordens, e nunca as etapas de produção (são internas do laboratório).
// As regras dos dados estão em ordens.esquemas.ts.

// Os dados do paciente e da ordem (POST e PATCH)
interface DadosOrdem {
  nome_medico_responsavel?: string;
  nome_paciente?: string;
  sexo_paciente?: string;
  idade_paciente?: number;
  data_proxima_consulta?: string;
  observacoes?: string;
  prazo_entrega?: string;
  natureza?: string;
}

// Um trabalho da encomenda nova
interface TrabalhoNovo {
  tipo_trabalho_id: number;
  cor?: string;
  dentes: number[];
}

// A encomenda nova: a ordem e os seus trabalhos
interface DadosEncomenda extends DadosOrdem {
  cliente_id?: number;
  trabalhos: TrabalhoNovo[];
}

// Os estados para que o Colaborador pode passar uma ordem: em espera (standby) e de volta à produção
const ESTADOS_DO_COLABORADOR = ['Em espera', 'Por iniciar', 'Em processamento'];

export async function rotasOrdens(app: FastifyInstance) {
  // Esquemas com nome, usados pelas respostas das leituras
  app.addSchema(esquemaTrabalho);
  app.addSchema(esquemaOrdem);

  const laboratorio = exigirCargo('Administrador', 'Colaborador');

  // GET /api/v1/ordens: a clínica vê as suas; o Administrador vê todas; o Colaborador vê as aceites
  // GET /api/v1/ordens?estado=Em%20avaliação: só as ordens nesse estado
  app.get('/ordens', { schema: listarOrdens, preHandler: exigirLogin }, async (request) => {
    const { estado } = request.query as { estado?: string };
    const eClinica = request.user.cargo === 'Cliente';
    // "$1 IS NULL OR ..." quer dizer: se o filtro não vier, não filtra.
    // $3: os estados que ficam de fora (para o Colaborador: "Em avaliação" e "Rejeitado").
    // Cada ordem já traz os seus trabalhos (coluna trabalhos da vista).
    const resultado = await bd.query(
      `SELECT * FROM vw_ordem_trabalho
       WHERE ($1::bigint IS NULL OR cliente_id = $1)
         AND ($2::text IS NULL OR estado = $2)
         AND NOT (estado = ANY($3::text[]))
       ORDER BY data_criacao DESC`,
      [
        eClinica ? request.user.cliente_id : null,
        estado ?? null,
        request.user.cargo === 'Colaborador' ? ESTADOS_SO_ADMINISTRADOR : [],
      ],
    );
    return resultado.rows;
  });

  // GET /api/v1/ordens/resumo: os números do painel do laboratório (a vista devolve sempre uma linha)
  app.get('/ordens/resumo', { schema: resumoOrdens, preHandler: laboratorio }, async () => {
    const resultado = await bd.query('SELECT * FROM vw_resumo_ordens');
    return resultado.rows[0];
  });

  // GET /api/v1/ordens/1: uma ordem, com os seus trabalhos
  app.get('/ordens/:id', { schema: obterOrdem, preHandler: exigirLogin }, async (request, reply) => {
    const { id } = request.params as { id: number };
    const eClinica = request.user.cargo === 'Cliente';
    const resultado = await bd.query('SELECT * FROM vw_ordem_trabalho WHERE id = $1', [id]);
    const ordem = resultado.rows[0];
    // Ordem que não existe, de outra clínica, ou que o Colaborador não vê: 404 em todos os casos.
    if (
      !ordem ||
      (eClinica && ordem.cliente_id !== request.user.cliente_id) ||
      !colaboradorVeEstado(request.user, ordem.estado)
    ) {
      return enviarErro(reply, 404, 'A ordem de trabalho não existe.');
    }
    return ordem;
  });

  // POST /api/v1/ordens: cria a encomenda (a ordem e os seus trabalhos, tudo de uma vez)
  app.post('/ordens', { schema: criarOrdem, preHandler: exigirCargo('Cliente', 'Administrador') }, async (request, reply) => {
    const dados = request.body as DadosEncomenda;

    // A clínica cria para si própria; o Administrador indica para que clínica é.
    let clienteId: number | null;
    if (request.user.cargo === 'Cliente') {
      if (dados.cliente_id !== undefined && dados.cliente_id !== request.user.cliente_id) {
        return enviarErro(reply, 403, 'Uma clínica só pode criar encomendas para si própria.');
      }
      clienteId = request.user.cliente_id;
    } else {
      if (dados.cliente_id === undefined) {
        return enviarErro(reply, 400, 'Indique o cliente_id da clínica.');
      }
      clienteId = dados.cliente_id;
    }

    // A ordem e os trabalhos gravam-se de uma vez, na função fn_criar_encomenda: se um trabalho tiver
    // um erro, não fica nada gravado. Cada trabalho recebe as etapas do seu tipo. A natureza é da
    // encomenda (vale para todos os trabalhos). Os trabalhos vão como uma lista JSON (jsonb).
    const resultado = await escreverComo(
      request.user.id,
      `SELECT fn_criar_encomenda(
         p_cliente_id              => $1,
         p_criado_por              => $2,
         p_nome_medico_responsavel => $3,
         p_nome_paciente           => $4,
         p_sexo_paciente           => $5,
         p_idade_paciente          => $6,
         p_data_proxima_consulta   => $7,
         p_observacoes             => $8,
         p_trabalhos               => $9::jsonb,
         p_natureza                => $10
       ) AS id`,
      [
        clienteId,
        request.user.id,
        dados.nome_medico_responsavel,
        dados.nome_paciente,
        dados.sexo_paciente,
        dados.idade_paciente,
        dados.data_proxima_consulta,
        dados.observacoes,
        JSON.stringify(dados.trabalhos),
        dados.natureza,
      ],
    );
    return enviarCriado(reply, 'ordens', resultado.rows[0].id);
  });

  // PATCH /api/v1/ordens/1: o Administrador altera os dados da ordem (só os campos que vierem)
  app.patch('/ordens/:id', { schema: alterarOrdem, preHandler: exigirCargo('Administrador') }, async (request) => {
    const { id } = request.params as { id: number };
    const dados = request.body as DadosOrdem;
    const resultado = await escreverComo(
      request.user.id,
      `SELECT fn_ordem_trabalho_crud(
         p_operacao                => 'UPDATE',
         p_id                      => $1,
         p_nome_medico_responsavel => $2,
         p_nome_paciente           => $3,
         p_sexo_paciente           => $4,
         p_idade_paciente          => $5,
         p_data_proxima_consulta   => $6,
         p_observacoes             => $7,
         p_prazo_entrega           => $8,
         p_natureza                => $9
       ) AS id`,
      [
        id,
        dados.nome_medico_responsavel,
        dados.nome_paciente,
        dados.sexo_paciente,
        dados.idade_paciente,
        dados.data_proxima_consulta,
        dados.observacoes,
        dados.prazo_entrega,
        dados.natureza,
      ],
    );
    return resultado.rows[0];
  });

  // POST /api/v1/ordens/1/aceitar com { "prazo_entrega": "2026-12-20" }: o Administrador aceita a ordem
  app.post('/ordens/:id/aceitar', { schema: aceitarOrdem, preHandler: exigirCargo('Administrador') }, async (request) => {
    const { id } = request.params as { id: number };
    const { prazo_entrega } = request.body as { prazo_entrega: string };
    await escreverComo(request.user.id, 'CALL pr_aceitar_ordem($1, $2, $3)', [id, request.user.id, prazo_entrega]);
    return { id };
  });

  // POST /api/v1/ordens/1/estado com { "estado": "Em espera", "motivo": "..." }: muda o estado da ordem.
  // O Administrador pode passar a qualquer estado que a BD deixe. O Colaborador só pode pôr a ordem
  // em espera (standby) e retomá-la ("Por iniciar" ou "Em processamento"); o resto é do Administrador.
  app.post('/ordens/:id/estado', { schema: mudarEstadoOrdem, preHandler: laboratorio }, async (request, reply) => {
    const { id } = request.params as { id: number };
    const { estado, motivo } = request.body as { estado: string; motivo?: string };
    if (request.user.cargo === 'Colaborador') {
      if (!(await podeVerOrdem(request.user, id))) {
        return enviarErro(reply, 404, 'A ordem de trabalho não existe.');
      }
      if (!ESTADOS_DO_COLABORADOR.includes(estado)) {
        return enviarErro(reply, 403, `Só o Administrador pode passar a ordem para "${estado}".`);
      }
    }
    await escreverComo(request.user.id, 'CALL pr_mudar_estado_ordem($1, $2, $3, $4)', [
      id,
      request.user.id,
      estado,
      motivo ?? null,
    ]);
    return { id };
  });
}
