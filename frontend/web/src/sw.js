// Service worker do site (regra de AI3): guarda a interface do site no navegador,
// para o site abrir mesmo sem rede e mais depressa.
//
// Este ficheiro não é usado tal como está: no build (npm run build), o vite.config.ts troca
// __VERSAO__ e __FICHEIROS__ pela versão e pelos ficheiros dessa versão do site
// (os nomes mudam em cada versão, ex.: /assets/index-DfJEtbl5.js) e grava-o em dist/sw.js.
// No PC (npm run dev) não há service worker.
//
// Regras:
//   - interface (index.html, JavaScript, CSS, imagens): cache primeiro, numa cache com a versão no nome;
//   - API (/api/...): passa sempre à rede. A Cache API só separa as respostas pelo endereço,
//     não pelo cookie: se guardasse a lista de uma pessoa, outra pessoa no mesmo navegador podia vê-la.
//
// Versão nova do site: o navegador vê que o sw.js mudou e instala-o, mas a versão nova fica à espera
// até a pessoa carregar em "Atualizar a aplicação" (components/AvisoAtualizacao.tsx).

const VERSAO = '__VERSAO__'
const CACHE_INTERFACE = `interface-${VERSAO}`

// Os ficheiros da interface desta versão (nenhum tem dados pessoais: esses vêm da API)
const FICHEIROS_INTERFACE = __FICHEIROS__
const caminhosInterface = new Set(FICHEIROS_INTERFACE)

// Instalar: guarda todos os ficheiros da interface desta versão
self.addEventListener('install', (evento) => {
  evento.waitUntil(
    caches.open(CACHE_INTERFACE).then((cache) => cache.addAll(FICHEIROS_INTERFACE)),
  )
})

// Ativar: apaga as caches da interface das versões antigas e passa a controlar as páginas abertas
self.addEventListener('activate', (evento) => {
  evento.waitUntil(
    (async () => {
      const nomes = await caches.keys()
      const antigas = nomes.filter((nome) => nome.startsWith('interface-') && nome !== CACHE_INTERFACE)
      await Promise.all(antigas.map((nome) => caches.delete(nome)))
      await self.clients.claim()
    })(),
  )
})

// Cache primeiro: se o ficheiro está guardado, responde logo com ele; se não, vai à rede e guarda-o.
// ignoreVary: o servidor pode responder com "Vary: Origin", e o index.html pede o JavaScript e o CSS
// com crossorigin (com Origin); sem isto, a cópia guardada no install (sem Origin) não servia.
async function cachePrimeiro(pedido) {
  const cache = await caches.open(CACHE_INTERFACE)
  const guardada = await cache.match(pedido, { ignoreSearch: true, ignoreVary: true })
  if (guardada) {
    return guardada
  }
  const resposta = await fetch(pedido)
  if (resposta.ok) {
    await cache.put(pedido, resposta.clone())
  }
  return resposta
}

self.addEventListener('fetch', (evento) => {
  const pedido = evento.request
  if (pedido.method !== 'GET') {
    return // escritas: passam sempre à rede
  }
  const url = new URL(pedido.url)
  if (url.origin !== self.location.origin) {
    return // outros sites (ex.: tipos de letra): o navegador trata deles
  }
  if (url.pathname.startsWith('/api/')) {
    return // API: sempre à rede
  }
  if (caminhosInterface.has(url.pathname)) {
    evento.respondWith(cachePrimeiro(pedido))
  }
})

// O botão "Atualizar a aplicação" pede à versão nova (à espera) para tomar conta do site
self.addEventListener('message', (evento) => {
  if (evento.data?.tipo === 'ativar') {
    self.skipWaiting()
  }
})
