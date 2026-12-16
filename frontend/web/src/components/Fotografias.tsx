import { useEffect, useState } from 'react'
import { enderecoFicheiro } from '../api'
import type { FicheiroApi } from '../conversoes'
import { AppIcon } from './icons'

// Fotografias em miniatura (aba Ficheiros e notas) e a fotografia ampliada.
// A imagem vem de GET /ficheiros/:id: o site e a API estão no mesmo endereço,
// por isso o navegador envia o cookie da sessão sozinho.
//
// Exemplo: <GaleriaFotografias fotos={fotos} podeApagar={(f) => ...} onApagar={(f) => ...} />

function quando(data: string) {
  return new Date(data).toLocaleString('pt-PT', {
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  })
}

// Uma miniatura: a imagem cortada em quadrado; se o navegador não a conseguir mostrar
// (ex.: HEIC), fica o ícone de imagem
function Miniatura({
  foto,
  pequena,
  onAbrir,
}: {
  foto: FicheiroApi
  pequena?: boolean
  onAbrir: () => void
}) {
  const [semImagem, setSemImagem] = useState(false)
  return (
    <button
      type="button"
      onClick={onAbrir}
      aria-label={`Ver a fotografia de ${foto.carregado_por}, ${quando(foto.data_carregamento)}`}
      title={`${foto.carregado_por} · ${quando(foto.data_carregamento)}`}
      className={`${
        pequena ? 'h-16 w-16' : 'h-28 w-28'
      } flex-shrink-0 overflow-hidden rounded-lg border border-[var(--line)] bg-[var(--paper)] hover:border-[var(--gold)] focus-visible:outline-2 focus-visible:outline-[var(--gold)]`}
    >
      {semImagem ? (
        <AppIcon name="image" className="mx-auto h-6 w-6 text-[var(--muted)]" />
      ) : (
        <img
          src={enderecoFicheiro(foto.id)}
          alt=""
          loading="lazy"
          onError={() => setSemImagem(true)}
          className="h-full w-full object-cover"
        />
      )}
    </button>
  )
}

// As miniaturas de várias fotografias; ao clicar, abre a fotografia ampliada.
// podeApagar e onApagar: mostram "Apagar" na fotografia ampliada (quem a enviou, ou o Administrador).
export function GaleriaFotografias({
  fotos,
  pequenas,
  podeApagar,
  onApagar,
}: {
  fotos: FicheiroApi[]
  pequenas?: boolean
  podeApagar?: (foto: FicheiroApi) => boolean
  onApagar?: (foto: FicheiroApi) => void
}) {
  const [aberta, setAberta] = useState<number | null>(null)
  return (
    <>
      <ul className="flex flex-wrap gap-2">
        {fotos.map((foto, i) => (
          <li key={foto.id}>
            <Miniatura
              foto={foto}
              pequena={pequenas}
              onAbrir={() => setAberta(i)}
            />
          </li>
        ))}
      </ul>
      {aberta !== null && fotos[aberta] && (
        <FotografiaAmpliada
          foto={fotos[aberta]}
          posicao={`${aberta + 1} de ${fotos.length}`}
          onAnterior={aberta > 0 ? () => setAberta(aberta - 1) : undefined}
          onSeguinte={
            aberta < fotos.length - 1 ? () => setAberta(aberta + 1) : undefined
          }
          onApagar={
            onApagar && podeApagar?.(fotos[aberta])
              ? () => {
                  const foto = fotos[aberta]
                  setAberta(null)
                  onApagar(foto)
                }
              : undefined
          }
          onFechar={() => setAberta(null)}
        />
      )}
    </>
  )
}

// A fotografia ampliada, por cima da página. Fecha com Esc; as setas mudam de fotografia.
function FotografiaAmpliada({
  foto,
  posicao,
  onAnterior,
  onSeguinte,
  onApagar,
  onFechar,
}: {
  foto: FicheiroApi
  posicao: string
  onAnterior?: () => void
  onSeguinte?: () => void
  onApagar?: () => void
  onFechar: () => void
}) {
  // A fotografia que falhou (ex.: HEIC); ao mudar de fotografia, a nova tenta outra vez
  const [falhou, setFalhou] = useState<number | null>(null)

  useEffect(() => {
    function tecla(evento: KeyboardEvent) {
      if (evento.key === 'Escape') onFechar()
      if (evento.key === 'ArrowLeft') onAnterior?.()
      if (evento.key === 'ArrowRight') onSeguinte?.()
    }
    window.addEventListener('keydown', tecla)
    return () => window.removeEventListener('keydown', tecla)
  }, [onFechar, onAnterior, onSeguinte])

  const botao =
    'inline-flex h-9 w-9 items-center justify-center rounded-md text-white hover:bg-white/15 focus-visible:outline-2 focus-visible:outline-white disabled:opacity-30'
  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label="Fotografia"
      className="fixed inset-0 z-50 flex flex-col bg-black/90"
    >
      <div className="flex items-center justify-between gap-3 px-4 py-3 text-white">
        <p className="text-[12px] opacity-80">
          {foto.carregado_por} · {quando(foto.data_carregamento)} · {posicao}
        </p>
        <div className="flex items-center gap-1">
          <a
            href={enderecoFicheiro(foto.id)}
            download={foto.nome}
            aria-label="Descarregar"
            title="Descarregar"
            className={botao}
          >
            <AppIcon name="download" className="h-4 w-4" />
          </a>
          {onApagar && (
            <button
              type="button"
              aria-label="Apagar fotografia"
              title="Apagar fotografia"
              onClick={onApagar}
              className={botao}
            >
              <AppIcon name="trash" className="h-4 w-4" />
            </button>
          )}
          <button
            type="button"
            aria-label="Fechar"
            title="Fechar"
            onClick={onFechar}
            className={botao}
          >
            <AppIcon name="x" className="h-5 w-5" />
          </button>
        </div>
      </div>
      <div className="flex min-h-0 flex-1 items-center justify-between gap-2 px-2 pb-4">
        <button
          type="button"
          aria-label="Fotografia anterior"
          onClick={onAnterior}
          disabled={!onAnterior}
          className={botao}
        >
          <AppIcon name="chevron-left" className="h-6 w-6" />
        </button>
        <div className="flex h-full min-w-0 flex-1 items-center justify-center">
          {falhou === foto.id ? (
            <p className="max-w-sm text-center text-[13px] text-white/80">
              Não é possível mostrar esta fotografia no navegador. Pode
              descarregá-la.
            </p>
          ) : (
            <img
              key={foto.id}
              src={enderecoFicheiro(foto.id)}
              alt={`Fotografia de ${foto.carregado_por}`}
              onError={() => setFalhou(foto.id)}
              className="max-h-full max-w-full object-contain"
            />
          )}
        </div>
        <button
          type="button"
          aria-label="Fotografia seguinte"
          onClick={onSeguinte}
          disabled={!onSeguinte}
          className={botao}
        >
          <AppIcon name="chevron-right" className="h-6 w-6" />
        </button>
      </div>
    </div>
  )
}
