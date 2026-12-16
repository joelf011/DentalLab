import { useId, useState } from 'react'
import { enderecoFicheiro, pedido } from '../api'
import type { FicheiroApi } from '../conversoes'
import { EXTENSOES_ANEXO, MARCA, problemaDoFicheiro } from '../anexos'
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

// O texto de uma nota: as linhas "Anexo: nome" passam a links para descarregar o ficheiro
export function TextoDaNota({
  texto,
  ficheiros,
}: {
  texto: string
  ficheiros: FicheiroApi[]
}) {
  const linhas = texto.split('\n')
  const corpo = linhas.filter((l) => !l.startsWith(MARCA)).join('\n')
  const anexos = linhas
    .filter((l) => l.startsWith(MARCA))
    .map((l) => l.slice(MARCA.length))
  return (
    <>
      {corpo.trim() && (
        <p className="text-[13px] leading-relaxed whitespace-pre-wrap">
          {corpo}
        </p>
      )}
      {anexos.length > 0 && (
        <ul className="mt-2 space-y-1">
          {anexos.map((nome, i) => {
            // Se houver vários com o mesmo nome, fica o mais recente
            const ficheiro = [...ficheiros]
              .reverse()
              .find((f) => f.nome === nome)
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

// Uma lista de ficheiros com o link para descarregar.
// Com quemSou e onApagado, mostra também "Apagar" nos ficheiros que essa pessoa enviou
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
  const podeApagar = (ficheiro: FicheiroApi) =>
    Boolean(quemSou && onApagado) &&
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

  if (!ficheiros.length)
    return <p className="text-[13px] text-[var(--muted)]">{vazio}</p>
  return (
    <>
      {aApagar && (
        <ConfirmDialog
          title="Apagar ficheiro"
          message={`O ficheiro "${aApagar.nome}" deixa de estar disponível para todos. Esta ação não se pode desfazer.`}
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
      <ul className="divide-y divide-[var(--line)]">
        {ficheiros.map((ficheiro) => (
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
            <div className="flex flex-shrink-0 items-center gap-4">
              <a
                href={enderecoFicheiro(ficheiro.id)}
                download={ficheiro.nome}
                className="text-[12px] font-semibold text-[var(--gold-ink)] hover:underline"
              >
                Descarregar
              </a>
              {podeApagar(ficheiro) && (
                <button
                  type="button"
                  onClick={() => setAApagar(ficheiro)}
                  className="text-[12px] font-semibold text-red-700 hover:underline"
                >
                  Apagar
                </button>
              )}
            </div>
          </li>
        ))}
      </ul>
    </>
  )
}
