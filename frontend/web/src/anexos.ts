import { enviarFicheiro } from './api'

// Anexos das notas: os ficheiros ficam na encomenda (POST /ordens/:id/ficheiros, a clínica vê-os)
// ou no trabalho (POST /trabalhos/:id/ficheiros, só o laboratório os vê).
// A nota leva no fim uma linha "Anexo: nome" por anexo; no site, essas linhas passam a links
// (components/Anexos.tsx). Os ids dos anexos vão com a nota: ficam ligados a ela e apagam-se com ela.

// As extensões que a API aceita (as mesmas da nova encomenda), até 50 MB cada
export const EXTENSOES_ANEXO =
  '.stl,.zip,.ply,.obj,.pdf,.jpg,.jpeg,.png,.heic,.webp'
const TAMANHO_MAXIMO = 50 * 1024 * 1024
export const MARCA = 'Anexo: '

function extensao(nome: string) {
  return nome.split('.').pop()?.toLowerCase() ?? ''
}

// O tipo que a API pede no envio (?tipo=), pela extensão
export function tipoDoFicheiro(nome: string) {
  const ext = extensao(nome)
  if (ext === 'stl') return 'STL'
  if (ext === 'pdf') return 'Documento'
  if (['jpg', 'jpeg', 'png', 'heic', 'webp'].includes(ext)) return 'Fotografia'
  return 'Outro'
}

// O problema de um ficheiro escolhido, ou '' se puder ser enviado
export function problemaDoFicheiro(ficheiro: File) {
  if (!EXTENSOES_ANEXO.split(',').includes('.' + extensao(ficheiro.name)))
    return `${ficheiro.name}: este tipo de ficheiro não é aceite.`
  if (ficheiro.size > TAMANHO_MAXIMO)
    return `${ficheiro.name}: tem mais de 50 MB.`
  return ''
}

// Envia os anexos, um de cada vez. Devolve os nomes e os ids dos que foram e os erros dos que falharam.
// Os ids vão depois com a nota ("ficheiros"), para os anexos ficarem ligados a ela e se apagarem com ela.
export async function enviarAnexos(caminho: string, anexos: File[]) {
  const enviados: string[] = []
  const ids: number[] = []
  const erros: string[] = []
  for (const anexo of anexos) {
    try {
      const { id } = await enviarFicheiro<{ id: number }>(
        caminho,
        tipoDoFicheiro(anexo.name),
        anexo,
      )
      enviados.push(anexo.name)
      ids.push(id)
    } catch (causa) {
      erros.push(
        `${anexo.name}: ${causa instanceof Error ? causa.message : 'não foi enviado.'}`,
      )
    }
  }
  return { enviados, ids, erros }
}

// O texto da nota com uma linha "Anexo: nome" por anexo enviado
export function textoComAnexos(texto: string, nomes: string[]) {
  const linhas = nomes.map((nome) => MARCA + nome)
  return [texto, ...linhas].filter(Boolean).join('\n')
}
