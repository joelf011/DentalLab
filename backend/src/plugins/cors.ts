import fastifyCors from '@fastify/cors';
import type { FastifyInstance } from 'fastify';
import { configuracao } from '../configuracao.ts';

// Páginas abertas no próprio PC, em qualquer porta: http://localhost:<porta> ou http://127.0.0.1:<porta>
const paginaDoPc = /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/;

// CORS: autoriza os sites React (CORS_ORIGENS no .env) a usar a API a partir do navegador.
// Sem isto, o navegador bloqueia os pedidos do React (localhost:5173) para a API (localhost:3000).
// Também autoriza páginas abertas no próprio PC de quem programa: a app Flutter no Chrome
// (flutter run -d chrome) abre numa porta diferente de cada vez. Só uma página a correr nesse PC
// tem um destes endereços.
// A app Flutter no telemóvel não é um navegador, por isso não precisa disto.
export function registarCors(app: FastifyInstance) {
  app.register(fastifyCors, {
    origin: (origem, responder) => {
      // origem undefined: pedido que não vem de uma página (app no telemóvel, curl...)
      const autorizada = origem === undefined || configuracao.corsOrigens.includes(origem) || paginaDoPc.test(origem);
      responder(null, autorizada);
    },
    // PATCH: alterar só alguns campos de um registo. PUT: substituir (ex.: a palavra-passe).
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'],
    // O site pode enviar o cookie da sessão (no fetch: credentials: 'include').
    // Só funciona com os sites indicados em CORS_ORIGENS (nunca com "qualquer site").
    credentials: true,
    // Cabeçalhos da resposta que o JavaScript do site pode ler (o navegador esconde os outros):
    // o endereço do registo criado e o motivo de um 401.
    exposedHeaders: ['Location', 'WWW-Authenticate'],
  });
}
