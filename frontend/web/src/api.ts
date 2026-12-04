// Pedidos à API do DentalLab (documentação das rotas: <URL_API>/docs).
// O endereço é /api/v1, no próprio site: no PC (npm run dev), o Vite passa estes pedidos à API
// (vite.config.ts); online, é o Vercel (vercel.json). Por omissão, os dois usam a API do Render.
// Pode trocar-se no .env do site (VITE_URL_API), mas o cookie da sessão só funciona com o mesmo endereço do site.
export const URL_API: string = import.meta.env.VITE_URL_API ?? '/api/v1'

type Metodo = 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE'

// Erro devolvido pela API. A mensagem já vem pronta a mostrar ao utilizador.
// O codigo é o código HTTP (401 sem sessão, 403 sem permissão, 404 não existe...); 0 = sem ligação.
// Os detalhes dizem que campo está mal, quando a API recusa os dados (400).
export class ErroApi extends Error {
  codigo: number
  detalhes: { campo: string; problema: string }[]

  constructor(
    codigo: number,
    mensagem: string,
    detalhes: { campo: string; problema: string }[] = [],
  ) {
    super(mensagem)
    this.codigo = codigo
    this.detalhes = detalhes
  }
}

// Lê a resposta da API: devolve os dados, ou lança um ErroApi.
async function lerResposta<T>(resposta: Response): Promise<T> {
  // 204: correu bem e não há dados
  if (resposta.status === 204) {
    return undefined as T
  }
  const dados = await resposta.json().catch(() => null)
  if (!resposta.ok) {
    throw new ErroApi(
      resposta.status,
      dados?.mensagem ?? 'Ocorreu um erro. Tente novamente.',
      dados?.detalhes ?? [],
    )
  }
  return dados as T
}

// Faz um pedido à API e devolve os dados da resposta.
// O cookie da sessão vai sempre (credentials: 'include'): é ele que diz à API quem está ligado.
// Exemplo: const tipos = await pedido<TipoTrabalhoApi[]>('GET', '/tipos-trabalho')
export async function pedido<T = unknown>(
  metodo: Metodo,
  caminho: string,
  dados?: unknown,
): Promise<T> {
  let resposta: Response
  try {
    resposta = await fetch(`${URL_API}${caminho}`, {
      method: metodo,
      credentials: 'include',
      headers:
        dados === undefined
          ? undefined
          : { 'Content-Type': 'application/json' },
      body: dados === undefined ? undefined : JSON.stringify(dados),
    })
  } catch {
    throw new ErroApi(0, 'Não foi possível ligar ao servidor. Tente novamente.')
  }
  return lerResposta<T>(resposta)
}

// Envia um ficheiro (um de cada vez, até 50 MB).
// caminho: '/ordens/1/ficheiros' ou '/trabalhos/1/ficheiros'
// tipo: 'STL', 'Fotografia', 'Documento' ou 'Outro'
export async function enviarFicheiro<T = unknown>(
  caminho: string,
  tipo: string,
  ficheiro: File,
): Promise<T> {
  const formulario = new FormData()
  formulario.append('ficheiro', ficheiro)
  let resposta: Response
  try {
    resposta = await fetch(
      `${URL_API}${caminho}?tipo=${encodeURIComponent(tipo)}`,
      { method: 'POST', credentials: 'include', body: formulario },
    )
  } catch {
    throw new ErroApi(0, 'Não foi possível ligar ao servidor. Tente novamente.')
  }
  return lerResposta<T>(resposta)
}

// Endereço para descarregar um ficheiro (num link ou num <img>; o navegador envia o cookie sozinho)
export function enderecoFicheiro(id: number) {
  return `${URL_API}/ficheiros/${id}`
}
