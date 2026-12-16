import { useEffect, useRef, useState } from 'react'
import type { User, WorkNature, WorkOrder } from '../../data'
import { pedido } from '../../api'
import {
  paraWorkOrder,
  type TrabalhoApi,
  type TipoTrabalhoApi,
} from '../../conversoes'
import {
  Btn,
  DeadlineBadge,
  ErrorState,
  NatureBadge,
  Select,
  StatusBadge,
  useToast,
} from '../../components/ui'
import StepCompletion from '../../components/StepCompletion'
import { AppIcon } from '../../components/icons'
import type { StepTransition } from '../../workflow'
import {
  DEADLINE_OPTIONS,
  matchesDeadline,
  type DeadlineFilter,
} from '../../workFilters'

export type CollaboratorView = 'inicio' | 'disponiveis' | 'meus' | 'prazos'

const SECTION_TITLES: Record<CollaboratorView, string> = {
  inicio: 'Prioridades e Urgências',
  disponiveis: 'Trabalhos Disponíveis',
  meus: 'Trabalhos Atribuídos',
  prazos: 'Gestão de Prazos',
}

interface CollaboratorDashboardProps {
  user: User
  activeView: CollaboratorView
  onViewChange: (view: CollaboratorView) => void
  onSelectWork: (id: string) => void
}

// Mesmas regras de atribuição e execução da app do colaborador.
function etapaAtual(work: WorkOrder) {
  return work.steps.find((etapa) => etapa.status !== 'concluida')
}

function emProducao(work: WorkOrder) {
  return (
    work.estadoOrdem === 'Por iniciar' ||
    work.estadoOrdem === 'Em processamento'
  )
}

function estaDisponivel(work: WorkOrder) {
  const etapa = etapaAtual(work)
  return emProducao(work) && !!etapa && !etapa.collaboratorId
}

function WorkCard({
  work,
  onSelect,
}: {
  work: WorkOrder
  onSelect: () => void
}) {
  return (
    <button
      onClick={onSelect}
      className="w-full text-left bg-[#FFFFFF] border border-[#E5E7EB] rounded-xl p-4 hover:border-[#C9A227]/40 hover:shadow-sm active:bg-[#F9FAFB] transition-all"
    >
      <div className="flex items-start justify-between gap-3 mb-2">
        <div className="min-w-0">
          <p className="text-[10px] font-mono text-[#64748B]">{work.ref}</p>
          <p className="text-[13px] font-medium text-[#1F2937] leading-snug mt-0.5 truncate">
            {work.descricao || work.tipoName}
          </p>
          <p className="text-[11px] text-[#475569]">{work.clienteName}</p>
        </div>
        {work.prazo && (
          <DeadlineBadge prazo={work.prazo} status={work.status} />
        )}
      </div>
      <div className="flex items-center justify-between gap-3 mt-2 pt-2 border-t border-[#E5E7EB]">
        <div className="flex items-center gap-2 min-w-0">
          <NatureBadge natureza={work.natureza} />
          <span className="text-[11px] text-[#475569] truncate">
            {work.etapaAtual || '—'}
          </span>
        </div>
        <StatusBadge status={work.status} stage={work.etapaAtual || '—'} />
      </div>
    </button>
  )
}

function QueuedWorkCard({
  work,
  onSelect,
  onStart,
}: {
  work: WorkOrder
  onSelect: () => void
  onStart: () => void
}) {
  return (
    <div className="w-full bg-[#FFFFFF] border border-[#E5E7EB] rounded-xl px-5 py-4 hover:border-[#C9A227]/30 hover:shadow-sm transition-all">
      <div className="flex items-center gap-5">
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-2 mb-1.5">
            <span className="text-[10px] font-mono text-[#64748B]">
              {work.ref}
            </span>
            <span className="inline-flex items-center gap-1.5 px-2 py-1 rounded-md bg-slate-100 text-[9px] font-mono text-slate-700 uppercase tracking-wider">
              <span className="w-1.5 h-1.5 rounded-full bg-slate-400" />
              Por iniciar
            </span>
          </div>
          <button
            onClick={onSelect}
            className="block text-left text-[14px] font-medium text-[#1F2937] truncate"
          >
            {work.descricao || work.tipoName}
          </button>
          <div className="flex items-center gap-2 mt-2">
            <NatureBadge natureza={work.natureza} />
            <span className="text-[11px] text-[#475569]">
              {work.clienteName}
            </span>
            <span className="text-[#D1D5DB]">·</span>
            <span className="text-[11px] text-[#64748B]">
              {work.etapaAtual || '—'}
            </span>
          </div>
        </div>

        <div className="flex items-center gap-4 flex-shrink-0">
          {work.prazo && (
            <DeadlineBadge prazo={work.prazo} status={work.status} />
          )}
          <button
            onClick={onStart}
            className="inline-flex items-center justify-center gap-2 px-4 py-2.5 bg-[#C9A227] text-[#1F2937] rounded-lg text-[12px] font-semibold hover:bg-[#D4AF37] transition-colors shadow-sm"
          >
            <AppIcon name="play" className="h-3 w-3" />
            Iniciar Etapa
          </button>
        </div>
      </div>
    </div>
  )
}

function ActiveManagedWorkCard({
  work,
  onSelect,
  onStandby,
  onComplete,
  completing,
}: {
  work: WorkOrder
  onSelect: () => void
  onStandby: () => void
  onComplete: () => void
  completing: boolean
}) {
  return (
    <div className="w-full dark-active-work bg-emerald-50/35 border border-emerald-400/50 rounded-xl px-5 py-4 shadow-[0_0_18px_rgba(16,185,129,0.08)]">
      <div className="flex items-center gap-5">
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-2 mb-1.5">
            <span className="text-[10px] font-mono text-[#64748B]">
              {work.ref}
            </span>
            <span className="inline-flex items-center gap-1.5 px-2 py-1 rounded-md bg-emerald-50 dark-info-badge text-[9px] font-mono font-semibold text-emerald-800 uppercase tracking-wider">
              <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 dark-info-dot animate-pulse" />
              Em processamento
            </span>
          </div>
          <button
            onClick={onSelect}
            className="block text-left text-[14px] font-medium text-[#1F2937] truncate"
          >
            {work.descricao || work.tipoName}
          </button>
          <div className="flex items-center gap-2 mt-2">
            <NatureBadge natureza={work.natureza} />
            <span className="text-[11px] text-[#475569]">
              {work.clienteName}
            </span>
            <span className="text-[#D1D5DB]">·</span>
            <span className="text-[11px] text-emerald-800 dark-info-text">
              {work.etapaAtual || '—'}
            </span>
          </div>
        </div>

        <div className="flex items-center gap-2 flex-shrink-0">
          {work.prazo && (
            <DeadlineBadge prazo={work.prazo} status={work.status} />
          )}
          <button
            onClick={onStandby}
            disabled={completing}
            className="px-3.5 py-2.5 bg-[#FFFFFF] border border-[#D1D5DB] text-[#475569] rounded-lg text-[11px] font-semibold hover:border-amber-400 hover:text-amber-800 dark-warning-hover disabled:opacity-60 transition-colors"
          >
            Standby
          </button>
          <button
            onClick={onComplete}
            disabled={completing}
            className="inline-flex items-center gap-2 px-4 py-2.5 bg-emerald-600 text-white rounded-lg text-[11px] font-semibold hover:bg-emerald-700 disabled:opacity-70 transition-colors"
          >
            <AppIcon name="check" className="h-3.5 w-3.5" />
            {completing ? 'Etapa concluída' : 'Concluir Etapa'}
          </button>
        </div>
      </div>
    </div>
  )
}

export default function CollaboratorDashboard({
  user,
  activeView,
  onViewChange,
  onSelectWork,
}: CollaboratorDashboardProps) {
  const [trabalhos, setTrabalhos] = useState<WorkOrder[]>([])
  const [tipos, setTipos] = useState<string[]>([])
  const [aCarregar, setACarregar] = useState(true)
  const [erro, setErro] = useState('')
  const [versao, setVersao] = useState(0)
  const inicioPendente = useRef(false)
  const recarregar = () => setVersao((v) => v + 1)

  useEffect(() => {
    let atual = true
    Promise.all([
      pedido<TrabalhoApi[]>('GET', '/trabalhos?abertos=true'),
      pedido<TipoTrabalhoApi[]>('GET', '/tipos-trabalho?so_ativos=true'),
    ])
      .then(([lista, catalogo]) => {
        if (!atual) return
        setTrabalhos(lista.map(paraWorkOrder))
        setTipos(catalogo.map((tipo) => tipo.nome))
        setErro('')
      })
      .catch((causa) => {
        if (atual)
          setErro(
            causa instanceof Error
              ? causa.message
              : 'Não foi possível carregar os trabalhos.',
          )
      })
      .finally(() => {
        if (atual) setACarregar(false)
      })
    return () => {
      atual = false
    }
    // activeView: ao mudar de separador volta a pedir os trabalhos (outra pessoa pode ter assumido uma etapa)
  }, [versao, activeView])

  const [completionWorkId, setCompletionWorkId] = useState<string | null>(null)
  const [completionAction, setCompletionAction] =
    useState<StepTransition['action']>('advance')
  const [availableType, setAvailableType] = useState('')
  const [availableNature, setAvailableNature] = useState<WorkNature | ''>('')
  const [availableDeadline, setAvailableDeadline] = useState<DeadlineFilter>('')
  const completionWork = trabalhos.find((work) => work.id === completionWorkId)
  const isCompleting = completionWorkId !== null
  const { show, ToastEl } = useToast()
  const eMeu = (work: WorkOrder) => etapaAtual(work)?.collaboratorId === user.id
  const emExecucao = (work: WorkOrder) =>
    work.estadoOrdem === 'Em processamento' &&
    eMeu(work) &&
    !!etapaAtual(work)?.startedAt
  const urgente = (work: WorkOrder) =>
    work.diasParaPrazo != null && work.diasParaPrazo <= 3
  const myWorks = trabalhos.filter(eMeu)
  const inProgress = myWorks.filter(emExecucao)
  const available = trabalhos.filter(estaDisponivel)
  const filteredAvailable = available.filter(
    (work) =>
      (!availableType || work.tipoName === availableType) &&
      (!availableNature || work.natureza === availableNature) &&
      matchesDeadline(work, availableDeadline),
  )
  const urgent = trabalhos
    .filter(urgente)
    .sort((a, b) => a.diasParaPrazo! - b.diasParaPrazo!)
  const priorities = [...myWorks]
    .sort(
      (a, b) =>
        Number(emExecucao(b)) - Number(emExecucao(a)) ||
        (a.prazo ? new Date(a.prazo).getTime() : Infinity) -
          (b.prazo ? new Date(b.prazo).getTime() : Infinity),
    )
    .slice(0, 3)

  const lists: Record<CollaboratorView, WorkOrder[]> = {
    inicio: priorities,
    disponiveis: filteredAvailable,
    meus: myWorks,
    prazos: urgent,
  }
  const visibleWorks = lists[activeView]

  const iniciarEtapa = async (work: WorkOrder) => {
    const etapa = etapaAtual(work)
    if (!etapa || inicioPendente.current) return
    inicioPendente.current = true
    try {
      await pedido('POST', `/etapas-trabalho/${etapa.id}/assumir`)
      show('Etapa iniciada')
      recarregar()
      onViewChange('meus')
    } catch (causa) {
      show(
        causa instanceof Error
          ? causa.message
          : 'Não foi possível iniciar a etapa.',
        'error',
      )
    } finally {
      inicioPendente.current = false
    }
  }

  const completeWork = (
    workId: string,
    action: StepTransition['action'] = 'advance',
  ) => {
    setCompletionAction(action)
    setCompletionWorkId(workId)
  }

  return (
    <div className="flex-1 overflow-y-auto">
      {ToastEl}
      {completionWork && (
        <StepCompletion
          key={completionWork.id}
          work={completionWork}
          user={user}
          initialAction={completionAction}
          onClose={() => setCompletionWorkId(null)}
          onDone={() => {
            setCompletionWorkId(null)
            recarregar()
            show('Etapa atualizada com sucesso')
          }}
        />
      )}
      <div className="p-4 md:p-[35px] max-w-[1500px] space-y-6">
        {aCarregar ? (
          <p role="status">A carregar trabalhos...</p>
        ) : erro ? (
          <ErrorState message={erro} onRetry={recarregar} />
        ) : (
          <>
            {activeView === 'inicio' && (
              <>
                <div>
                  <p className="text-[22px] font-serif text-[#1F2937] leading-tight">
                    Olá, {user.name}
                  </p>
                  <p className="text-[12px] text-[#64748B] mt-1">Colaborador</p>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                  {[
                    {
                      id: 'meus' as CollaboratorView,
                      label: 'Ativos',
                      value: myWorks.length,
                      color: 'text-slate-700',
                      tone: 'neutral',
                      background: 'bg-slate-100 border-slate-200',
                    },
                    {
                      id: 'meus' as CollaboratorView,
                      label: 'Em execução',
                      value: inProgress.length,
                      color: 'text-amber-800',
                      tone: 'info',
                      background: 'bg-amber-50 border-amber-100',
                    },
                    {
                      id: 'prazos' as CollaboratorView,
                      label: 'Urgentes',
                      value: urgent.length,
                      color: 'text-red-800',
                      tone: 'warning',
                      background: 'bg-red-50 border-red-100',
                    },
                  ].map((item) => (
                    <button
                      key={item.label}
                      onClick={() => onViewChange(item.id)}
                      data-tone={item.value === 0 ? undefined : item.tone}
                      className={`flex flex-col gap-1.5 p-4 rounded-xl border text-left hover:shadow-sm active:opacity-80 transition-all dark-kpi ${item.background}`}
                    >
                      <p
                        className={`text-[28px] font-serif leading-none dark-kpi-value ${item.color}`}
                      >
                        {item.value}
                      </p>
                      <p className="text-[10px] text-[#475569] leading-tight">
                        {item.label}
                      </p>
                    </button>
                  ))}
                </div>
              </>
            )}

            <div className="flex items-center justify-between gap-4">
              <p className="text-[14px] font-semibold text-[#1F2937]">
                {SECTION_TITLES[activeView]}
              </p>
              {activeView === 'inicio' && (
                <button
                  onClick={() => onViewChange('prazos')}
                  className="text-[11px] text-[#64748B] hover:text-[#C9A227] transition-colors"
                >
                  Ver todos →
                </button>
              )}
            </div>

            {activeView === 'disponiveis' && (
              <div className="flex flex-wrap items-end gap-3 rounded-xl border border-[var(--line)] bg-[var(--surface)] p-4">
                <div className="min-w-52 flex-1">
                  <Select
                    label="Tipo de trabalho"
                    value={availableType}
                    onChange={setAvailableType}
                    options={tipos.map((tipo) => ({
                      value: tipo,
                      label: tipo,
                    }))}
                  />
                </div>
                <div className="min-w-44 flex-1">
                  <Select
                    label="Natureza"
                    value={availableNature}
                    onChange={(value) =>
                      setAvailableNature(value as WorkNature | '')
                    }
                    options={[
                      { value: 'fisico', label: 'Físico' },
                      { value: 'digital', label: 'Digital' },
                    ]}
                  />
                </div>
                <div className="min-w-44 flex-1">
                  <Select
                    label="Urgência / Prazo"
                    value={availableDeadline}
                    onChange={(value) =>
                      setAvailableDeadline(value as DeadlineFilter)
                    }
                    options={DEADLINE_OPTIONS.filter((option) => option.value)}
                  />
                </div>
                {(availableType || availableNature || availableDeadline) && (
                  <Btn
                    variant="ghost"
                    onClick={() => {
                      setAvailableType('')
                      setAvailableNature('')
                      setAvailableDeadline('')
                    }}
                  >
                    Limpar filtros
                  </Btn>
                )}
                <span className="pb-2 text-[11px] font-mono text-[var(--muted)]">
                  {filteredAvailable.length} trabalho
                  {filteredAvailable.length !== 1 ? 's' : ''}
                </span>
              </div>
            )}

            <div
              className={
                activeView === 'inicio'
                  ? 'grid grid-cols-1 gap-5 xl:grid-cols-2'
                  : 'space-y-2.5'
              }
            >
              {activeView === 'inicio' ? (
                <>
                  <section className="rounded-xl border border-[#E5E7EB] bg-[#FFFFFF] p-4">
                    <div className="mb-4 flex items-center justify-between">
                      <div>
                        <p className="text-[13px] font-semibold text-[#1F2937]">
                          Disponíveis
                        </p>
                        <p className="mt-0.5 text-[10px] text-[#64748B]">
                          Fila partilhada pronta a assumir
                        </p>
                      </div>
                      <span className="rounded-full bg-[var(--processing-soft)] px-2.5 py-1 text-[10px] font-semibold text-[var(--processing)]">
                        {available.length}
                      </span>
                    </div>
                    <div className="space-y-2.5">
                      {available.slice(0, 4).map((work) => (
                        <WorkCard
                          key={work.id}
                          work={work}
                          onSelect={() => onSelectWork(work.id)}
                        />
                      ))}
                    </div>
                  </section>
                  <section className="rounded-xl border border-[#E5E7EB] bg-[#FFFFFF] p-4">
                    <div className="mb-4 flex items-center justify-between">
                      <div>
                        <p className="text-[13px] font-semibold text-[#1F2937]">
                          Os Meus Trabalhos
                        </p>
                        <p className="mt-0.5 text-[10px] text-[#64748B]">
                          Etapas atribuídas e em curso
                        </p>
                      </div>
                      <span className="rounded-full bg-[var(--success-soft)] px-2.5 py-1 text-[10px] font-semibold text-[var(--success)]">
                        {myWorks.length}
                      </span>
                    </div>
                    <div className="space-y-2.5">
                      {myWorks
                        .slice(0, 4)
                        .map((work) =>
                          inProgress.includes(work) ? (
                            <ActiveManagedWorkCard
                              key={work.id}
                              work={work}
                              onSelect={() => onSelectWork(work.id)}
                              onStandby={() => completeWork(work.id, 'standby')}
                              onComplete={() => completeWork(work.id)}
                              completing={isCompleting}
                            />
                          ) : (
                            <WorkCard
                              key={work.id}
                              work={work}
                              onSelect={() => onSelectWork(work.id)}
                            />
                          ),
                        )}
                    </div>
                  </section>
                  <section className="rounded-xl border border-[#E5E7EB] bg-white p-4 xl:col-span-2">
                    <p className="mb-4 text-[13px] font-semibold text-[#1F2937]">
                      Prioridades
                    </p>
                    <div className="space-y-2.5">
                      {priorities.map((work) => (
                        <WorkCard
                          key={work.id}
                          work={work}
                          onSelect={() => onSelectWork(work.id)}
                        />
                      ))}
                      {priorities.length === 0 && (
                        <p className="text-[12px] text-[#64748B]">
                          Sem trabalhos prioritários.
                        </p>
                      )}
                    </div>
                  </section>
                </>
              ) : visibleWorks.length === 0 ? (
                <div className="flex flex-col items-center justify-center py-16 text-center bg-[#FFFFFF] border border-[#E5E7EB] rounded-xl">
                  <AppIcon
                    name="inbox"
                    className="h-8 w-8 text-[#D1D5DB] mb-3"
                  />
                  <p className="text-[13px] text-[#6B7280] font-serif">
                    Sem trabalhos
                  </p>
                </div>
              ) : activeView === 'meus' ? (
                visibleWorks.map((work) =>
                  inProgress.includes(work) ? (
                    <ActiveManagedWorkCard
                      key={work.id}
                      work={work}
                      onSelect={() => onSelectWork(work.id)}
                      onStandby={() => completeWork(work.id, 'standby')}
                      onComplete={() => completeWork(work.id)}
                      completing={isCompleting}
                    />
                  ) : emProducao(work) && !etapaAtual(work)?.startedAt ? (
                    <QueuedWorkCard
                      key={work.id}
                      work={work}
                      onSelect={() => onSelectWork(work.id)}
                      onStart={() => iniciarEtapa(work)}
                    />
                  ) : (
                    <WorkCard
                      key={work.id}
                      work={work}
                      onSelect={() => onSelectWork(work.id)}
                    />
                  ),
                )
              ) : (
                visibleWorks.map((work) => (
                  <WorkCard
                    key={work.id}
                    work={work}
                    onSelect={() => onSelectWork(work.id)}
                  />
                ))
              )}
            </div>
          </>
        )}
      </div>
    </div>
  )
}
