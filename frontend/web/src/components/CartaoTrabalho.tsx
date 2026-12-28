import type { ReactNode } from 'react'
import type { WorkOrder } from '../data'
import { DeadlineBadge, NatureBadge } from './ui'

// Cartões das listas de trabalhos do colaborador (Os Meus Trabalhos e Disponíveis).

// O cartão de um trabalho: carregar em qualquer sítio abre o trabalho.
// À esquerda: referência, estado, descrição, natureza, clínica e etapa; à direita: prazo e botões.
// Os botões (children) não abrem o trabalho: o clique neles não passa para o cartão.
// O trabalho em curso tem uma barra verde à esquerda.
export function CartaoTrabalho({
  work,
  selo,
  emCurso = false,
  onSelect,
  children,
}: {
  work: WorkOrder
  selo: ReactNode
  emCurso?: boolean
  onSelect: () => void
  children?: ReactNode
}) {
  return (
    <div
      onClick={onSelect}
      title="Abrir o trabalho"
      className={`group flex items-center gap-4 flex-wrap bg-[var(--surface)] border border-[var(--line)] rounded-xl px-5 py-4 cursor-pointer hover:shadow-sm hover:border-[#C9A227]/40 transition-all ${
        emCurso ? 'border-l-4 border-l-emerald-500' : ''
      }`}
    >
      <div className="flex-1 min-w-[240px]">
        <div className="flex items-center gap-2 flex-wrap">
          <span className="text-[10px] font-mono text-[var(--muted)]">
            {work.ref}
          </span>
          {selo}
        </div>
        {/* Também é um botão, para se poder abrir o trabalho com o teclado */}
        <button
          onClick={(event) => {
            event.stopPropagation()
            onSelect()
          }}
          className="mt-1.5 block max-w-full truncate text-left text-[14px] font-medium text-[var(--ink)] group-hover:text-[var(--gold-ink)]"
        >
          {work.descricao || work.tipoName}
        </button>
        <div className="flex items-center gap-2 mt-2 flex-wrap text-[11px] text-[var(--muted)]">
          <NatureBadge natureza={work.natureza} />
          <span>{work.clienteName}</span>
          <span className="text-[#D1D5DB]">·</span>
          <span>
            Etapa:{' '}
            <span
              className={
                emCurso
                  ? 'text-emerald-700 font-medium dark-info-text'
                  : 'text-[var(--ink)]'
              }
            >
              {work.etapaAtual || '—'}
            </span>
          </span>
        </div>
      </div>
      {work.prazo && <DeadlineBadge prazo={work.prazo} status={work.status} />}
      {children && (
        <div
          onClick={(event) => event.stopPropagation()}
          className="flex items-center gap-2 cursor-default"
        >
          {children}
        </div>
      )}
    </div>
  )
}

// Um selo pequeno com um ponto de cor (Por iniciar, Em processamento, Em espera)
export function Selo({
  texto,
  fundo,
  ponto,
}: {
  texto: string
  fundo: string
  ponto: string
}) {
  return (
    <span
      className={`inline-flex items-center gap-1.5 px-2 py-1 rounded-md text-[9px] font-mono font-semibold uppercase tracking-wider ${fundo}`}
    >
      <span className={`w-1.5 h-1.5 rounded-full ${ponto}`} />
      {texto}
    </span>
  )
}
