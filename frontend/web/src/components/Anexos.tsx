import { useId, useState } from 'react'
import { enderecoFicheiro, pedido } from '../api'
import type { FicheiroApi } from '../conversoes'
import {
  EXTENSOES_ANEXO,
  MARCA,
  problemaDoFicheiro,
  tipoDoFicheiro,
} from '../anexos'
import { GaleriaFotografias } from './Fotografias'
import { AppIcon } from './icons'
import { ConfirmDialog } from './ui'

// Anexos das notas e listas de ficheiros, usados pela clínica e pelo laboratório
// (as funções de envio estão em anexos.ts).

// Escolher anexos: o botão e a lista dos escolhidos (com "×" para tirar)
export function EscolherAnexos({
  anexos,
  onChange,
  onErro,
  disabled,
}: {
  anexos: File[]
  onChange: (anexos: File[]) => void
  onErro: (mensagem: string) => void
  disabled?: boolean
}) {
  const id = useId()
  return (
    <div className="space-y-2">
      <label
        htmlFor={id}
        className={`inline-flex items-center gap-1.5 text-[12px] font-semibold text-[var(--gold-ink)] ${
          disabled ? 'opacity-40' : 'cursor-pointer hover:underline'
        }`}
      >
        <AppIcon name="paperclip" className="h-4 w-4" />
        Anexar ficheiros
      </label>
      <input
        id={id}
        type="file"
        multiple
        accept={EXTENSOES_ANEXO}
        disabled={disabled}
        className="sr-only"
        onChange={(e) => {
          const escolhidos = Array.from(e.target.files ?? [])
          const problemas = escolhidos.map(problemaDoFicheiro).filter(Boolean)
          onErro(problemas.join(' '))
          onChange([
            ...anexos,
            ...escolhidos.filter((f) => !problemaDoFicheiro(f)),
          ])
          e.target.value = '' // para se poder escolher outra vez o mesmo ficheiro
        }}
      />
      {anexos.length > 0 && (
        <ul className="flex flex-wrap gap-2">
          {anexos.map((anexo, i) => (
            <li
              key={`${anexo.name}-${i}`}
              className="inline-flex items-center gap-1.5 rounded-md border border-[var(--line)] bg-[var(--paper)] px-2 py-1 text-[11px]"
            >
              {anexo.name}
              <button
                type="button"
                aria-label={`Tirar ${anexo.name}`}
                disabled={disabled}
                onClick={() => onChange(anexos.filter((_, j) => j !== i))}
                className="text-[var(--muted)] hover:text-red-700"
              >
                <AppIcon name="x" className="h-3 w-3" />
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}

// É anexo de uma nota? (comentario_id com o id da nota). Sem o campo (uma API mais antiga)
// ou com null, é um ficheiro solto.
function eAnexoDeNota(ficheiro: FicheiroApi) {
  return typeof ficheiro.comentario_id === 'number'
}

// É uma fotografia? (pela extensão: .jpg, .jpeg, .png, .heic ou .webp)
function eFotografia(ficheiro: FicheiroApi) {
  return tipoDoFicheiro(ficheiro.nome) === 'Fotografia'
}

// O ficheiro de um anexo: o que está ligado à nota com esse nome; nas notas antigas (sem ligação),
// o ficheiro solto mais recente com esse nome
function ficheiroDoAnexo(
  ficheiros: FicheiroApi[],
  nome: string,
  notaId?: number,
) {
  const ligado = ficheiros.find(
    (f) =>
      notaId !== undefined && f.comentario_id === notaId && f.nome === nome,
  )
  return (
    ligado ??
    [...ficheiros].reverse().find((f) => !eAnexoDeNota(f) && f.nome === nome)
  )
}

// O texto de uma nota: as linhas "Anexo: nome" passam a links para descarregar o ficheiro;
// as fotografias aparecem em miniatura (clicar amplia)
export function TextoDaNota({
  texto,
  ficheiros,
  notaId,
}: {
  texto: string
  ficheiros: FicheiroApi[]
  notaId?: number
}) {
  const linhas = texto.split('\n')
  const corpo = linhas.filter((l) => !l.startsWith(MARCA)).join('\n')
  const anexos = linhas
    .filter((l) => l.startsWith(MARCA))
    .map((l) => l.slice(MARCA.length))
  // As fotografias (com o ficheiro encontrado) vão para as miniaturas; o resto fica em links
  const fotos = anexos
    .map((nome) => ficheiroDoAnexo(ficheiros, nome, notaId))
    .filter((f): f is FicheiroApi => f !== undefined && eFotografia(f))
  const outros = anexos.filter((nome) => !fotos.some((f) => f.nome === nome))
  return (
    <>
      {corpo.trim() && (
        <p className="text-[13px] leading-relaxed whitespace-pre-wrap">
          {corpo}
        </p>
      )}
      {fotos.length > 0 && (
        <div className="mt-2">
          <GaleriaFotografias fotos={fotos} pequenas />
        </div>
      )}
      {outros.length > 0 && (
        <ul className="mt-2 space-y-1">
          {outros.map((nome, i) => {
            const ficheiro = ficheiroDoAnexo(ficheiros, nome, notaId)
            return (
              <li key={`${nome}-${i}`} className="text-[12px]">
                {ficheiro ? (
                  <a
                    href={enderecoFicheiro(ficheiro.id)}
                    download={ficheiro.nome}
                    className="inline-flex items-center gap-1.5 text-[var(--gold-ink)] font-semibold hover:underline"
                  >
                    <AppIcon name="paperclip" className="h-3.5 w-3.5" />
                    {nome}
                  </a>
                ) : (
                  <span className="inline-flex items-center gap-1.5 text-[var(--muted)]">
                    <AppIcon name="paperclip" className="h-3.5 w-3.5" />
                    {nome}
                  </span>
                )}
              </li>
            )
          })}
        </ul>
      )}
    </>
  )
}

// Os subtítulos dentro de cada grupo de ficheiros ("Fotografias", "Outros ficheiros")
const SUBTITULO =
  'mb-2 text-[11px] font-semibold uppercase tracking-wide text-[var(--muted)]'

// Os botões só com ícone (Descarregar, Apagar): quadrados, com fundo ao passar o rato
const BOTAO_ICONE =
  'inline-flex h-8 w-8 items-center justify-center rounded-md hover:bg-[var(--paper)] focus-visible:outline-2 focus-visible:outline-[var(--gold)]'

// Uma lista de ficheiros, em dois grupos:
// - os ficheiros soltos (enviados na aba Ficheiros, com a encomenda ou pela app): Descarregar e Apagar;
// - os anexos das notas: só Descarregar, porque se apagam com a nota (na aba Notas).
// Em cada grupo, as fotografias ficam em miniaturas (clicar amplia) e os outros ficheiros numa lista.
// Com quemSou e onApagado, mostra Apagar nos ficheiros que essa pessoa enviou
// (o Administrador pode apagar todos): DELETE /ficheiros/:id, depois de confirmar.
export function ListaFicheiros({
  ficheiros,
  vazio,
  quemSou,
  onApagado,
}: {
  ficheiros: FicheiroApi[]
  vazio: string
  quemSou?: { id: string; admin: boolean }
  onApagado?: () => void
}) {
  const [aApagar, setAApagar] = useState<FicheiroApi | null>(null)
  const [erro, setErro] = useState('')
  const soltos = ficheiros.filter((f) => !eAnexoDeNota(f))
  const dasNotas = ficheiros.filter(eAnexoDeNota)
  const podeApagar = (ficheiro: FicheiroApi) =>
    Boolean(quemSou && onApagado) &&
    !eAnexoDeNota(ficheiro) &&
    (quemSou!.admin || String(ficheiro.carregado_por_id) === quemSou!.id)

  async function apagar(ficheiro: FicheiroApi) {
    setAApagar(null)
    setErro('')
    try {
      await pedido('DELETE', `/ficheiros/${ficheiro.id}`)
      onApagado?.()
    } catch (causa) {
      setErro(
        causa instanceof Error ? causa.message : 'Não foi possível apagar.',
      )
    }
  }

  // Uma linha: o nome, o tipo, quem enviou e quando, e os ícones
  function linha(ficheiro: FicheiroApi) {
    return (
      <li
        key={ficheiro.id}
        className="flex items-center justify-between gap-3 py-2.5"
      >
        <div className="min-w-0">
          <p className="text-[13px] text-[var(--ink)] truncate">
            {ficheiro.nome}
          </p>
          <p className="text-[11px] text-[var(--muted)]">
            {ficheiro.tipo} · {ficheiro.carregado_por} ·{' '}
            {new Date(ficheiro.data_carregamento).toLocaleString('pt-PT', {
              day: '2-digit',
              month: '2-digit',
              year: 'numeric',
              hour: '2-digit',
              minute: '2-digit',
            })}
          </p>
        </div>
        <div className="flex flex-shrink-0 items-center gap-1">
          <a
            href={enderecoFicheiro(ficheiro.id)}
            download={ficheiro.nome}
            aria-label={`Descarregar ${ficheiro.nome}`}
            title="Descarregar"
            className={`${BOTAO_ICONE} text-[var(--gold-ink)]`}
          >
            <AppIcon name="download" className="h-4 w-4" />
          </a>
          {podeApagar(ficheiro) && (
            <button
              type="button"
              aria-label={`Apagar ${ficheiro.nome}`}
              title="Apagar ficheiro"
              onClick={() => setAApagar(ficheiro)}
              className={`${BOTAO_ICONE} text-red-700`}
            >
              <AppIcon name="trash" className="h-4 w-4" />
            </button>
          )}
          {/* Sem Apagar: o espaço fica vazio, para os ícones ficarem em coluna */}
          {quemSou && onApagado && !podeApagar(ficheiro) && (
            <span className="h-8 w-8" aria-hidden="true" />
          )}
        </div>
      </li>
    )
  }

  // Um grupo: as fotografias em miniaturas e, por baixo, os outros ficheiros em lista
  function grupo(lista: FicheiroApi[]) {
    const fotos = lista.filter(eFotografia)
    const outros = lista.filter((f) => !eFotografia(f))
    return (
      <>
        {fotos.length > 0 && (
          <div className="py-2">
            <p className={SUBTITULO}>Fotografias ({fotos.length})</p>
            <GaleriaFotografias
              fotos={fotos}
              podeApagar={podeApagar}
              onApagar={setAApagar}
            />
          </div>
        )}
        {outros.length > 0 && (
          <>
            {fotos.length > 0 && (
              <p className={`${SUBTITULO} mt-3`}>Outros ficheiros</p>
            )}
            <ul className="divide-y divide-[var(--line)]">
              {outros.map(linha)}
            </ul>
          </>
        )}
      </>
    )
  }

  if (!ficheiros.length)
    return <p className="text-[13px] text-[var(--muted)]">{vazio}</p>
  return (
    <>
      {aApagar && (
        <ConfirmDialog
          title={eFotografia(aApagar) ? 'Apagar fotografia' : 'Apagar ficheiro'}
          message={`${
            eFotografia(aApagar)
              ? 'A fotografia'
              : `O ficheiro "${aApagar.nome}"`
          } deixa de estar disponível para todos. Esta ação não se pode desfazer.`}
          confirmLabel="Apagar"
          danger
          onCancel={() => setAApagar(null)}
          onConfirm={() => void apagar(aApagar)}
        />
      )}
      {erro && (
        <p role="alert" className="text-[12px] text-red-700 mb-2">
          {erro}
        </p>
      )}
      {soltos.length > 0 && grupo(soltos)}
      {dasNotas.length > 0 && (
        <div className={soltos.length > 0 ? 'mt-4' : ''}>
          <p className="text-[12px] font-semibold text-[var(--ink)]">
            Anexos das notas
          </p>
          <p className="text-[11px] text-[var(--muted)]">
            Apagam-se com a nota, na aba Notas.
          </p>
          <div className="mt-2">{grupo(dasNotas)}</div>
        </div>
      )}
    </>
  )
}
