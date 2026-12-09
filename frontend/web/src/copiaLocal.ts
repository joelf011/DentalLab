// Cópia local das leituras principais da API, no IndexedDB do navegador (regra de AI3).
// Serve para o site mostrar a última informação quando não há ligação à API (só para ler).
//
// Quem a usa é o pedido() do api.ts:
//   - cada leitura da lista abaixo que corre bem fica guardada (guardarCopia);
//   - se a API não responder, devolve a cópia guardada (lerCopia);
//   - ao terminar sessão, ao entrar com uma conta e quando a sessão expira, apaga tudo (apagarCopias),
//     para a pessoa seguinte no mesmo navegador não ver os dados da anterior.
//
// Os ficheiros do site (interface) não ficam aqui: esses estão na cache do service worker (src/sw.js).

// As leituras que ficam guardadas: a sessão, as encomendas, os trabalhos e as notificações
const CAMINHOS_GUARDADOS = [
  /^\/sessao$/,
  /^\/ordens(\?.*)?$/, // lista das encomendas
  /^\/ordens\/resumo$/, // números do painel
  /^\/ordens\/\d+$/, // detalhe de uma encomenda
  /^\/ordens\/\d+\/(comentarios|ficheiros)$/,
  /^\/trabalhos(\?.*)?$/, // lista dos trabalhos (ex.: /trabalhos?abertos=true)
  /^\/trabalhos\/\d+$/, // detalhe de um trabalho
  /^\/notificacoes(\?.*)?$/,
]

export function guardaCopia(caminho: string) {
  return CAMINHOS_GUARDADOS.some((padrao) => padrao.test(caminho))
}

// Uma cópia guardada: os dados da resposta e quando foram guardados
export interface Copia {
  caminho: string
  dados: unknown
  guardadaEm: string // data ISO
}

const NOME_BD = 'dentallab'
const LOJA = 'copias'

// Abre a base de dados do navegador (na primeira vez, cria a "loja" das cópias)
function abrirBd(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    const abertura = indexedDB.open(NOME_BD, 1)
    abertura.onupgradeneeded = () => {
      abertura.result.createObjectStore(LOJA, { keyPath: 'caminho' })
    }
    abertura.onsuccess = () => resolve(abertura.result)
    abertura.onerror = () => reject(abertura.error)
  })
}

// Faz uma operação na loja das cópias e devolve o resultado
async function naLoja<T>(
  modo: IDBTransactionMode,
  operacao: (loja: IDBObjectStore) => IDBRequest<T>,
): Promise<T> {
  const bd = await abrirBd()
  try {
    return await new Promise<T>((resolve, reject) => {
      const pedido = operacao(bd.transaction(LOJA, modo).objectStore(LOJA))
      pedido.onsuccess = () => resolve(pedido.result)
      pedido.onerror = () => reject(pedido.error)
    })
  } finally {
    bd.close()
  }
}

// As três funções nunca dão erro: se o navegador não deixar usar o IndexedDB
// (ex.: algumas janelas privadas), o site funciona na mesma, só sem cópia.

export async function guardarCopia(caminho: string, dados: unknown) {
  const copia: Copia = { caminho, dados, guardadaEm: new Date().toISOString() }
  await naLoja('readwrite', (loja) => loja.put(copia)).catch(() => undefined)
}

export async function lerCopia(caminho: string): Promise<Copia | undefined> {
  return naLoja<Copia | undefined>('readonly', (loja) =>
    loja.get(caminho),
  ).catch(() => undefined)
}

export async function apagarCopias() {
  await naLoja('readwrite', (loja) => loja.clear()).catch(() => undefined)
}

// Avisa o ecrã (components/AvisoSemLigacao.tsx) se o que está a ver é uma cópia:
// com a data da cópia, ou null quando a API voltou a responder.
export function avisarCopia(guardadaEm: string | null) {
  window.dispatchEvent(new CustomEvent('copia-local', { detail: guardadaEm }))
}
