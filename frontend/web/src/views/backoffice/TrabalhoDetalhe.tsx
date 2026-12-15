import { pedido } from '../../api'
import {
  paraHistorico,
  paraWorkOrder,
  type ComentarioApi,
  type OrdemApi,
  type TrabalhoApi,
} from '../../conversoes'
import { guardarEdicao } from '../../guardarEdicao'
import { AppIcon, fileIconName, type IconName } from '../../components/icons'
import OrderTimeline from '../../components/OrderTimeline'
import { useEffect, useState } from 'react'
import {
  WORK_ORDERS,
  TIMELINE_EVENTS,
  NOTES,
  type WorkOrder,
  type WorkOrderStep,
  type InternalNote,
  type TimelineEvent,
  type UserRole,
  type User,
} from '../../data'
import {
  StatusBadge,
  NatureBadge,
  DeadlineBadge,
  Avatar,
  GoldDivider,
  SectionTitle,
  Btn,
  Modal,
  Textarea,
  Field,
  STEP_STATUS,
  useToast,
  WarningBanner,
  VisibilityBadge,
  ErrorState,
} from '../../components/ui'
import StepCompletion from '../../components/StepCompletion'
import {
  canManageMockStep,
  claimMockStep,
  isMockWorkClaimable,
  updateMockNotes,
  updateMockWork,
  useMockWorkState,
} from '../../mockWorkStore'
import EditWorkModal from '../../components/EditWorkModal'

// ─── Odontogram ───────────────────────────────────────────────────────────────

const FDI_TEETH = {
  upperRight: [18, 17, 16, 15, 14, 13, 12, 11],
  upperLeft: [21, 22, 23, 24, 25, 26, 27, 28],
  lowerLeft: [31, 32, 33, 34, 35, 36, 37, 38],
  lowerRight: [48, 47, 46, 45, 44, 43, 42, 41],
}

function ToothIcon({
  n,
  selected,
  onClick,
}: {
  n: number
  selected: boolean
  onClick: () => void
}) {
  const molar = n % 10 >= 6 || n % 10 === 8
  const premolar = n % 10 >= 4 && n % 10 <= 5
  return (
    <button
      onClick={onClick}
      title={`Dente ${n}`}
      className="flex h-14 w-11 flex-col items-center justify-center gap-1 group transition-all"
    >
      <span className="text-[10px] font-mono font-semibold text-[#6B7280] group-hover:text-[#C9A227] transition-colors">
        {n}
      </span>
      <svg
        width={molar ? 34 : premolar ? 28 : 23}
        height={30}
        viewBox="0 0 22 22"
      >
        <rect
          x="2"
          y="4"
          width={molar ? 18 : premolar ? 14 : 10}
          height="16"
          rx="4"
          className={`transition-all ${
            selected
              ? 'fill-[#C9A227] stroke-[#D4AF37]'
              : 'fill-[#F9FAFB] stroke-[#9CA3AF] group-hover:fill-[#C9A227]/20 group-hover:stroke-[#C9A227]/60'
          }`}
          strokeWidth="1.5"
        />
        {molar && (
          <rect
            x="7"
            y="8"
            width="8"
            height="8"
            rx="2"
            className={selected ? 'fill-[#1F2937]/30' : 'fill-[#E5E7EB]'}
          />
        )}
      </svg>
    </button>
  )
}

function Odontogram({
  selected,
  onChange,
  readOnly,
}: {
  selected: number[]
  onChange?: (t: number[]) => void
  readOnly?: boolean
}) {
  const toggle = (n: number) => {
    if (readOnly || !onChange) return
    onChange(
      selected.includes(n) ? selected.filter((x) => x !== n) : [...selected, n],
    )
  }
  const Row = ({ teeth }: { teeth: number[] }) => (
    <div className="flex justify-center gap-1">
      {teeth.map((n) => (
        <ToothIcon
          key={n}
          n={n}
          selected={selected.includes(n)}
          onClick={() => toggle(n)}
        />
      ))}
    </div>
  )

  return (
    <div className="min-w-[760px] space-y-2 rounded-xl border border-[#E5E7EB] bg-[#FFFFFF] px-6 py-5">
      <div className="flex justify-center gap-8 mb-1">
        <span className="text-[9px] font-mono text-[#9CA3AF] uppercase">
          Sup. Direito
        </span>
        <span className="text-[9px] font-mono text-[#9CA3AF] uppercase">
          Sup. Esquerdo
        </span>
      </div>
      <div className="flex justify-center gap-1">
        <Row teeth={FDI_TEETH.upperRight} />
        <div className="w-px bg-[#E5E7EB] self-stretch mx-1" />
        <Row teeth={FDI_TEETH.upperLeft} />
      </div>
      <div className="h-px bg-[#E5E7EB] my-3" />
      <div className="flex justify-center gap-1">
        <Row teeth={FDI_TEETH.lowerRight.slice().reverse()} />
        <div className="w-px bg-[#E5E7EB] self-stretch mx-1" />
        <Row teeth={FDI_TEETH.lowerLeft} />
      </div>
      <div className="flex justify-center gap-8 mt-1">
        <span className="text-[9px] font-mono text-[#9CA3AF] uppercase">
          Inf. Direito
        </span>
        <span className="text-[9px] font-mono text-[#9CA3AF] uppercase">
          Inf. Esquerdo
        </span>
      </div>
      {selected.length > 0 && (
        <p className="text-[12px] text-[#C9A227] font-mono text-center pt-2">
          Dentes intervencionados:{' '}
          {[...selected].sort((a, b) => a - b).join(', ')}
        </p>
      )}
    </div>
  )
}

// ─── Process stepper ──────────────────────────────────────────────────────────

function ProcessStep({
  step,
  isLast,
}: {
  step: WorkOrderStep
  isLast: boolean
}) {
  const cfg = STEP_STATUS[step.status]
  const done = step.status === 'concluida'
  const active = step.status === 'em_execucao'
  const standby = step.status === 'standby'

  return (
    <div className="flex gap-4">
      <div className="flex flex-col items-center">
        <div
          className={`w-7 h-7 rounded-full border-2 flex items-center justify-center flex-shrink-0 text-[11px] font-mono ${cfg.ring}`}
        >
          {done ? (
            <span className="text-emerald-700 text-xs">✓</span>
          ) : standby ? (
            <span className="text-orange-700 text-xs">⊠</span>
          ) : active ? (
            <span className="w-2.5 h-2.5 rounded-full bg-amber-400 animate-pulse" />
          ) : (
            <span className="text-[#6B7280]" />
          )}
        </div>
        {!isLast && (
          <div
            className={`w-px flex-1 mt-1 ${
              done
                ? 'bg-emerald-500/25'
                : active
                  ? 'bg-amber-400/25'
                  : 'bg-[#E5E7EB]'
            }`}
            style={{ minHeight: 24 }}
          />
        )}
      </div>
      <div className="flex-1 pb-5">
        <div className="flex items-start justify-between gap-2">
          <div>
            <p className={`text-[13px] font-medium ${cfg.color}`}>
              {step.name}
            </p>
            {step.collaboratorName && (
              <div className="flex items-center gap-1.5 mt-1">
                <Avatar name={step.collaboratorName} size="xs" />
                <span className="text-[11px] text-[#64748B]">
                  {step.collaboratorName}
                </span>
              </div>
            )}
          </div>
          <div className="text-right flex-shrink-0">
            {step.startedAt && (
              <p className="text-[10px] font-mono text-[#6B7280]">
                início: {new Date(step.startedAt).toLocaleDateString('pt-PT')}
              </p>
            )}
            {step.completedAt && (
              <p className="text-[10px] font-mono text-[var(--badge-success-text)]">
                fim: {new Date(step.completedAt).toLocaleDateString('pt-PT')}
              </p>
            )}
          </div>
        </div>
        {step.standbyReason && (
          <div className="mt-2 px-3 py-2 bg-orange-400/8 border border-orange-400/20 rounded-sm">
            <p className="text-[11px] text-[var(--badge-standby-text)] italic">
              Motivo: {step.standbyReason}
            </p>
          </div>
        )}
      </div>
    </div>
  )
}

// ─── Modals ───────────────────────────────────────────────────────────────────

function AcceptWorkModal({
  work,
  onClose,
  onAccept,
}: {
  work: WorkOrder
  onClose: () => void
  onAccept: (prazo: string) => Promise<void> | void
}) {
  const [prazo, setPrazo] = useState(work.prazo)
  const [error, setError] = useState('')
  const [submitting, setSubmitting] = useState(false)

  const handleAccept = async () => {
    if (submitting) return
    if (!prazo) {
      setError('O prazo é obrigatório para aceitar o trabalho.')
      return
    }
    setSubmitting(true)
    setError('')
    try {
      await onAccept(prazo)
      onClose()
    } catch (cause) {
      setError(
        cause instanceof Error
          ? cause.message
          : 'Não foi possível aceitar o trabalho.',
      )
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <Modal title="Aceitar Trabalho" subtitle={work.ref} onClose={onClose}>
      <div className="p-6 space-y-5">
        <div className="bg-[#FFFFFF] rounded-sm border border-[#E5E7EB] p-4 space-y-2">
          <p className="text-[13px] text-[#1F2937]">{work.descricao}</p>
          <p className="text-[11px] text-[#64748B]">
            {work.clienteName} · {work.medico}
          </p>
          <div className="flex gap-2 mt-2">
            <NatureBadge natureza={work.natureza} />
            <span className="text-[11px] font-mono text-[#64748B]">
              {work.tipoName}
            </span>
          </div>
        </div>

        <div className="space-y-1">
          <label className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider">
            Processo atribuído
          </label>
          <div className="px-3 py-2 bg-[#FFFFFF] border border-[#E5E7EB] rounded-sm">
            <p className="text-[12px] text-[#1F2937]">{work.tipoName}</p>
            <p className="text-[10px] text-[#64748B] font-mono mt-0.5">
              {work.steps.length} etapa{work.steps.length === 1 ? '' : 's'}
              {work.steps.length > 0
                ? ` · ${work.steps[0].name} → ${work.steps[work.steps.length - 1].name}`
                : ''}
            </p>
          </div>
        </div>

        <div className="space-y-1">
          <label className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider">
            Prazo de entrega <span className="text-[#C9A227]">*</span>
          </label>
          <input
            type="date"
            value={prazo}
            onChange={(e) => {
              setPrazo(e.target.value)
              setError('')
            }}
            min={new Date().toISOString().split('T')[0]}
            className="w-full px-3 py-2 bg-[#FFFFFF] border border-[#E5E7EB] rounded-sm text-[13px] text-[#1F2937] focus:border-[#C9A227]/50 focus:outline-none"
          />
          {error && (
            <p className="text-[11px] text-red-700 flex items-center gap-1">
              <span>!</span> {error}
            </p>
          )}
        </div>

        <div className="flex justify-end gap-2 pt-2">
          <Btn variant="ghost" onClick={onClose} disabled={submitting}>
            Cancelar
          </Btn>
          <Btn
            variant="primary"
            onClick={() => void handleAccept()}
            disabled={submitting}
          >
            {submitting ? 'A aceitar...' : 'Aceitar Trabalho'}
          </Btn>
        </div>
      </div>
    </Modal>
  )
}

function ReopenWorkModal({
  work,
  onClose,
  onReopen,
}: {
  work: WorkOrder
  onClose: () => void
  onReopen: (
    prazo: string,
    stepIds: string[],
    reason: string,
  ) => Promise<void> | void
}) {
  const [prazo, setPrazo] = useState(work.prazo)
  const [reason, setReason] = useState('')
  const [selectedSteps, setSelectedSteps] = useState<string[]>([])
  const [error, setError] = useState('')
  const [submitting, setSubmitting] = useState(false)

  const toggleStep = (stepId: string) => {
    setSelectedSteps((current) =>
      current.includes(stepId)
        ? current.filter((id) => id !== stepId)
        : [...current, stepId],
    )
    setError('')
  }

  const handleReopen = async () => {
    if (submitting) return
    if (!prazo) {
      setError('Defina o novo prazo de entrega.')
      return
    }
    if (!selectedSteps.length) {
      setError('Selecione pelo menos uma etapa a reabrir.')
      return
    }
    if (!reason.trim()) {
      setError('Indique o motivo da reabertura.')
      return
    }
    setSubmitting(true)
    setError('')
    try {
      await onReopen(prazo, selectedSteps, reason.trim())
      onClose()
    } catch (cause) {
      setError(
        cause instanceof Error
          ? cause.message
          : 'Não foi possível reabrir o trabalho.',
      )
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <Modal
      title="Reabrir Trabalho Arquivado"
      subtitle={work.ref}
      onClose={onClose}
    >
      <div className="p-6 space-y-5">
        <div className="px-4 py-3 bg-amber-400/10 border border-amber-400/25 rounded-sm">
          <p className="text-[11px] text-amber-800">
            O trabalho regressará à produção e as etapas selecionadas serão
            reiniciadas sem eliminar o histórico existente.
          </p>
        </div>

        <div className="space-y-2">
          <SectionTitle>Etapas a reabrir</SectionTitle>
          <div className="max-h-48 overflow-y-auto border border-[#E5E7EB] rounded-sm divide-y divide-[#E5E7EB]">
            {work.steps.map((step) => (
              <label
                key={step.id}
                className="flex items-center gap-3 px-3 py-2.5 bg-[#FFFFFF] cursor-pointer hover:bg-[#F9FAFB]"
              >
                <input
                  type="checkbox"
                  checked={selectedSteps.includes(step.id)}
                  onChange={() => toggleStep(step.id)}
                  className="accent-[#C9A227]"
                />
                <span className="text-[12px] text-[#1F2937]">{step.name}</span>
                <span className="ml-auto text-[9px] font-mono text-[#6B7280]">
                  {STEP_STATUS[step.status].label}
                </span>
              </label>
            ))}
          </div>
        </div>

        <div className="space-y-1">
          <label className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider">
            Novo prazo de entrega
          </label>
          <input
            type="date"
            value={prazo}
            min={new Date().toISOString().split('T')[0]}
            onChange={(e) => {
              setPrazo(e.target.value)
              setError('')
            }}
            className="w-full px-3 py-2 bg-[#FFFFFF] border border-[#E5E7EB] rounded-sm text-[13px] text-[#1F2937] focus:border-[#C9A227]/50 focus:outline-none"
          />
        </div>

        <Textarea
          label="Motivo da reabertura"
          value={reason}
          onChange={(value) => {
            setReason(value)
            setError('')
          }}
          placeholder="Descreva o motivo para registo de auditoria..."
          rows={3}
        />
        {error && <p className="text-[11px] text-red-700">! {error}</p>}

        <div className="flex justify-end gap-2">
          <Btn variant="ghost" onClick={onClose} disabled={submitting}>
            Cancelar
          </Btn>
          <Btn
            variant="primary"
            onClick={() => void handleReopen()}
            disabled={submitting}
          >
            {submitting ? 'A reabrir...' : 'Confirmar Reabertura'}
          </Btn>
        </div>
      </div>
    </Modal>
  )
}

function AssumeStepModal({
  work,
  currentUser,
  onClose,
  onAssume,
}: {
  work: WorkOrder
  currentUser: User
  onClose: () => void
  onAssume: (stepId: string) => Promise<void> | void
}) {
  const availableSteps = work.steps.filter(
    (s) => s.status === 'nao_iniciado' || s.status === 'standby',
  )
  const [selectedStep, setSelectedStep] = useState(availableSteps[0]?.id ?? '')
  const [submitting, setSubmitting] = useState(false)

  const handleConfirm = async () => {
    if (!selectedStep || submitting) return
    setSubmitting(true)
    try {
      await onAssume(selectedStep)
      onClose()
    } catch {
      // a mensagem já aparece no aviso; o modal fica aberto
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <Modal title="Assumir Etapa" subtitle={work.ref} onClose={onClose}>
      <div className="p-6 space-y-5">
        <div className="bg-[#FFFFFF] rounded-sm border border-[#E5E7EB] p-4">
          <p className="text-[13px] text-[#1F2937]">{work.descricao}</p>
          <p className="text-[11px] text-[#64748B] mt-1">
            {work.clienteName}
            {work.prazo
              ? ` · Prazo: ${new Date(work.prazo).toLocaleDateString('pt-PT')}`
              : ''}
          </p>
        </div>

        <div className="space-y-2">
          <SectionTitle>Etapas disponíveis</SectionTitle>
          {availableSteps.length === 0 ? (
            <p className="text-[12px] text-[#64748B]">
              Sem etapas disponíveis para assumir.
            </p>
          ) : (
            availableSteps.map((s) => (
              <button
                key={s.id}
                type="button"
                onClick={() => setSelectedStep(s.id)}
                className={`w-full flex items-center gap-3 px-4 py-3 rounded-sm border text-left transition-colors ${
                  selectedStep === s.id
                    ? 'border-[#C9A227]/50 bg-[#C9A227]/8'
                    : 'border-[#E5E7EB] bg-[#FFFFFF] hover:border-[#9CA3AF]'
                }`}
              >
                <div
                  className={`w-2 h-2 rounded-full flex-shrink-0 ${
                    selectedStep === s.id ? 'bg-[#C9A227]' : 'bg-[#9CA3AF]'
                  }`}
                />
                <div>
                  <p className="text-[13px] text-[#1F2937]">{s.name}</p>
                  {s.status === 'standby' && (
                    <p className="text-[10px] text-orange-700 font-mono mt-0.5">
                      Retomar do standby
                    </p>
                  )}
                </div>
              </button>
            ))
          )}
        </div>

        <div className="space-y-1">
          <SectionTitle>Colaborador atual</SectionTitle>
          <div className="flex items-center gap-2">
            <Avatar name={currentUser.name} size="xs" />
            <span className="text-[12px] text-[#1F2937]">
              {currentUser.name}
            </span>
            <span className="text-[10px] text-[#64748B] font-mono">
              — a assumir etapa
            </span>
          </div>
        </div>

        <div className="px-3 py-2 bg-[#FFFFFF] border border-[#E5E7EB] rounded-sm">
          <p className="text-[10px] font-mono text-[#6B7280]">
            Ao confirmar, será registado como responsável e o timestamp de
            início é marcado automaticamente.
          </p>
        </div>

        <div className="flex justify-end gap-2">
          <Btn variant="ghost" onClick={onClose} disabled={submitting}>
            Cancelar
          </Btn>
          <Btn
            variant="primary"
            disabled={!selectedStep || submitting}
            onClick={() => void handleConfirm()}
          >
            {submitting ? 'A assumir...' : 'Confirmar e Assumir'}
          </Btn>
        </div>
      </div>
    </Modal>
  )
}

// ─── Notes Section ────────────────────────────────────────────────────────────

function NotesSection({
  workId,
  isRealWork,
  userRole,
  author,
}: {
  workId: string
  isRealWork: boolean
  userRole: UserRole
  author: string
}) {
  useMockWorkState()
  const mockNotes = NOTES.filter((n) => n.workId === workId)
  const [apiNotes, setApiNotes] = useState<InternalNote[]>([])
  const [versao, setVersao] = useState(0)
  const recarregar = () => setVersao((v) => v + 1)
  const [content, setContent] = useState('')
  const [visibility, setVisibility] = useState<'interna' | 'cliente'>('interna')
  const [tab, setTab] = useState<'all' | 'interna' | 'cliente'>('all')
  const [saving, setSaving] = useState(false)
  const { show } = useToast()

  useEffect(() => {
    if (!isRealWork) return
    let atual = true
    pedido<ComentarioApi[]>('GET', `/trabalhos/${workId}/notas`)
      .then((lista) => {
        if (!atual) return
        setApiNotes(
          lista.map((item) => ({
            id: String(item.id),
            workId,
            content: item.conteudo,
            author: item.autor,
            authorRole: item.da_clinica ? 'clinica' : 'laboratorio',
            date: item.data_criacao,
            visibility: item.da_clinica ? 'cliente' : 'interna',
          })),
        )
      })
      .catch(() => {
        // Mantém lista atual se falhar
      })
    return () => {
      atual = false
    }
  }, [isRealWork, workId, versao])

  const notes = isRealWork ? apiNotes : mockNotes

  const add = async () => {
    if (!content.trim() || saving) return
    const texto = content.trim()
    if (isRealWork) {
      setSaving(true)
      try {
        await pedido('POST', `/trabalhos/${workId}/notas`, {
          conteudo: texto,
        })
        setContent('')
        recarregar()
      } catch (error) {
        show(
          error instanceof Error
            ? error.message
            : 'Não foi possível guardar a nota.',
          'error',
        )
      } finally {
        setSaving(false)
      }
      return
    }
    const note: InternalNote = {
      id: `n${Date.now()}`,
      workId,
      content: texto,
      author,
      authorRole: 'laboratorio',
      date: new Date().toISOString(),
      visibility,
    }
    updateMockNotes((prev) => [note, ...prev])
    setContent('')
  }

  const toggleNoteVisibility = (id: string) => {
    if (isRealWork) return
    updateMockNotes((prev) =>
      prev.map((n) =>
        n.id === id
          ? {
              ...n,
              visibility: n.visibility === 'interna' ? 'cliente' : 'interna',
            }
          : n,
      ),
    )
  }

  const filtered =
    tab === 'all' ? notes : notes.filter((n) => n.visibility === tab)
  const canEdit = userRole === 'admin' || userRole === 'colaborador'

  return (
    <div className="space-y-4">
      <div className="flex items-center gap-1 border-b border-[#E5E7EB]">
        {(
          [
            { id: 'all', label: 'Todas', count: notes.length },
            {
              id: 'interna',
              label: 'Internas',
              count: notes.filter((n) => n.visibility === 'interna').length,
            },
            {
              id: 'cliente',
              label: 'Visíveis ao cliente',
              count: notes.filter((n) => n.visibility === 'cliente').length,
            },
          ] as const
        ).map((t) => (
          <button
            key={t.id}
            onClick={() => setTab(t.id)}
            className={`px-3 py-2.5 text-[12px] font-medium border-b-2 transition-colors whitespace-nowrap ${
              tab === t.id
                ? 'border-[#C9A227] text-[#C9A227]'
                : 'border-transparent text-[#64748B] hover:text-[#1F2937]'
            }`}
          >
            {t.id !== 'all' && (
              <AppIcon
                name={t.id === 'interna' ? 'lock' : 'eye'}
                className="inline-block align-middle mr-1.5 h-3.5 w-3.5"
              />
            )}
            {t.label}
            <span className="ml-1.5 text-[10px] font-mono opacity-60">
              {t.count}
            </span>
          </button>
        ))}
      </div>

      {filtered.length === 0 ? (
        <p className="text-[12px] text-[#6B7280] py-4">
          Sem notas nesta categoria.
        </p>
      ) : (
        filtered.map((n) => (
          <div
            key={n.id}
            className={`p-3.5 rounded-sm border transition-colors ${
              n.visibility === 'cliente'
                ? 'bg-[var(--surface)] border-[var(--gold)]/40'
                : 'bg-[#FFFFFF] border-[#E5E7EB] hover:border-[#9CA3AF]'
            }`}
          >
            <div className="flex items-center justify-between gap-2 mb-2">
              <VisibilityBadge
                visibility={n.visibility}
                onChange={
                  !isRealWork &&
                  userRole === 'admin' &&
                  n.authorRole !== 'clinica'
                    ? () => toggleNoteVisibility(n.id)
                    : undefined
                }
              />
              {!isRealWork &&
                userRole === 'admin' &&
                n.authorRole !== 'clinica' && (
                  <span className="text-[9px] text-[#9CA3AF] font-mono">
                    clique para alterar
                  </span>
                )}
            </div>
            <p className="text-[12px] text-[#1F2937] leading-relaxed">
              {n.content}
            </p>
            <div className="flex items-center gap-2 mt-2.5">
              <Avatar name={n.author} size="xs" />
              <span className="text-[10px] text-[#64748B] font-mono">
                {n.author} ·{' '}
                {new Date(n.date).toLocaleDateString('pt-PT', {
                  day: '2-digit',
                  month: 'short',
                  hour: '2-digit',
                  minute: '2-digit',
                })}
              </span>
            </div>
          </div>
        ))
      )}

      {canEdit && (
        <div className="space-y-2.5 pt-3 border-t border-[#E5E7EB]">
          <textarea
            value={content}
            onChange={(e) => setContent(e.target.value)}
            placeholder="Adicionar nota interna..."
            rows={2}
            className="w-full px-3 py-2.5 bg-[#FFFFFF] border border-[#E5E7EB] rounded-sm text-[12px] text-[#1F2937] placeholder-[#9CA3AF] focus:border-[#C9A227]/50 focus:outline-none resize-none"
          />
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-1.5">
              <span className="text-[10px] text-[#6B7280]">Visibilidade:</span>
              {(isRealWork
                ? (['interna'] as const)
                : (['interna', 'cliente'] as const)
              ).map((v) => (
                <button
                  key={v}
                  type="button"
                  onClick={() => setVisibility(v)}
                  className={`text-[10px] font-mono px-2 py-1 rounded-sm border transition-all ${
                    visibility === v
                      ? v === 'cliente'
                        ? 'border-emerald-500/40 text-emerald-700 bg-emerald-400/10'
                        : 'border-zinc-500/40 text-slate-700 bg-zinc-500/10'
                      : 'border-[#E5E7EB] text-[#64748B] hover:text-[#1F2937]'
                  }`}
                >
                  <AppIcon
                    name={v === 'interna' ? 'lock' : 'eye'}
                    className="inline-block align-middle mr-1 h-3.5 w-3.5"
                  />
                  {v === 'interna' ? 'Interna' : 'Visível ao cliente'}
                </button>
              ))}
            </div>
            <Btn
              size="sm"
              variant="primary"
              onClick={() => void add()}
              disabled={!content.trim() || saving}
            >
              {saving ? 'A guardar...' : 'Guardar nota'}
            </Btn>
          </div>
        </div>
      )}
    </div>
  )
}

// ─── Files Section ────────────────────────────────────────────────────────────

type FileItem = {
  name: string
  visibility: 'interna' | 'cliente'
  size?: string
}
type FileSection = {
  label: string
  icon: IconName
  visibility: 'interna' | 'cliente'
  files: FileItem[]
}

function FilesSection({ natureza }: { natureza: 'fisico' | 'digital' }) {
  const [sections, setSections] = useState<FileSection[]>(
    natureza === 'digital'
      ? [
          {
            label: 'Ficheiros de Trabalho',
            icon: 'cube',
            visibility: 'interna',
            files: [
              {
                name: 'modelo_superior.stl',
                visibility: 'interna',
                size: '4.2 MB',
              },
              {
                name: 'modelo_inferior.stl',
                visibility: 'interna',
                size: '3.8 MB',
              },
              {
                name: 'antagonista.stl',
                visibility: 'interna',
                size: '2.1 MB',
              },
            ],
          },
          {
            label: 'Documentos',
            icon: 'file-text',
            visibility: 'interna',
            files: [
              {
                name: 'proposta_DSD_v2.pdf',
                visibility: 'cliente',
                size: '1.2 MB',
              },
              {
                name: 'instrucoes_tecnicas.pdf',
                visibility: 'interna',
                size: '0.4 MB',
              },
            ],
          },
          {
            label: 'Fotografias',
            icon: 'camera',
            visibility: 'interna',
            files: [
              {
                name: 'foto_scan_01.jpg',
                visibility: 'interna',
                size: '2.8 MB',
              },
              {
                name: 'foto_scan_02.jpg',
                visibility: 'interna',
                size: '3.1 MB',
              },
              {
                name: 'render_final.jpg',
                visibility: 'cliente',
                size: '5.4 MB',
              },
            ],
          },
        ]
      : [
          {
            label: 'Documentos de Entrada',
            icon: 'file-text',
            visibility: 'interna',
            files: [
              { name: 'prescricao.pdf', visibility: 'interna', size: '0.8 MB' },
              {
                name: 'rx_panoramico.jpg',
                visibility: 'interna',
                size: '4.5 MB',
              },
            ],
          },
          {
            label: 'Fotografias de Processo',
            icon: 'camera',
            visibility: 'interna',
            files: [
              {
                name: 'foto_impressao_01.jpg',
                visibility: 'interna',
                size: '3.2 MB',
              },
              {
                name: 'foto_gesso_01.jpg',
                visibility: 'interna',
                size: '2.7 MB',
              },
              {
                name: 'foto_enceramento_01.jpg',
                visibility: 'interna',
                size: '3.1 MB',
              },
              {
                name: 'foto_prova_final.jpg',
                visibility: 'cliente',
                size: '4.0 MB',
              },
            ],
          },
        ],
  )

  const toggleFileVisibility = (sectionLabel: string, fileName: string) => {
    setSections((prev) =>
      prev.map((s) =>
        s.label !== sectionLabel
          ? s
          : {
              ...s,
              files: s.files.map((f) =>
                f.name !== fileName
                  ? f
                  : {
                      ...f,
                      visibility:
                        f.visibility === 'interna' ? 'cliente' : 'interna',
                    },
              ),
            },
      ),
    )
  }

  const allFiles = sections.flatMap((s) => s.files)
  const clientCount = allFiles.filter((f) => f.visibility === 'cliente').length
  const totalCount = allFiles.length

  return (
    <div className="space-y-6">
      <div className="flex items-center gap-3 px-4 py-3 bg-[#FFFFFF] border border-[#E5E7EB] rounded-sm">
        <div className="flex-1">
          <p className="text-[11px] text-[#475569]">
            Visibilidade dos ficheiros
          </p>
          <p className="text-[12px] text-[#1F2937] mt-0.5">
            <span className="text-emerald-700 font-mono">{clientCount}</span> de{' '}
            <span className="font-mono">{totalCount}</span> ficheiros visíveis
            ao cliente
          </p>
        </div>
        <div className="flex gap-2">
          <span className="inline-flex items-center gap-1 px-2 py-1 text-[10px] font-mono text-emerald-700 bg-emerald-400/10 border border-emerald-400/20 rounded-sm">
            <AppIcon name="eye" className="h-3.5 w-3.5" /> {clientCount} cliente
          </span>
          <span className="inline-flex items-center gap-1 px-2 py-1 text-[10px] font-mono text-slate-500 bg-zinc-500/8 border border-zinc-500/15 rounded-sm">
            <AppIcon name="lock" className="h-3.5 w-3.5" />{' '}
            {totalCount - clientCount} interno
          </span>
        </div>
      </div>

      {sections.map((s) => (
        <div key={s.label}>
          <div className="flex items-center gap-2 mb-3">
            <AppIcon name={s.icon} className="h-4 w-4 text-[var(--muted)]" />
            <h4 className="text-[11px] font-mono text-[#64748B] uppercase tracking-wider">
              {s.label}
            </h4>
            <span className="text-[9px] font-mono text-[#9CA3AF]">
              {s.files.length} ficheiros
            </span>
          </div>

          {s.files.length === 0 ? (
            <div className="border border-dashed border-[#E5E7EB] rounded-sm py-5 flex flex-col items-center gap-2 text-center cursor-pointer hover:border-[#C9A227]/30 transition-colors">
              <AppIcon name="upload" className="h-6 w-6 text-[var(--muted)]" />
              <span className="text-[11px] text-[#6B7280]">
                Arrastar ficheiros ou clique para carregar
              </span>
            </div>
          ) : (
            <div className="space-y-1.5">
              {s.files.map((f) => {
                const isStl = f.name.endsWith('.stl')
                const isClient = f.visibility === 'cliente'
                return (
                  <div
                    key={f.name}
                    className={`flex items-center gap-3 px-3 py-2.5 rounded-sm border transition-colors ${
                      isStl
                        ? 'border-sky-400/25 bg-sky-950/30'
                        : isClient
                          ? 'border-emerald-500/20 bg-emerald-950/20'
                          : 'border-[#E5E7EB] bg-[#FFFFFF]'
                    }`}
                  >
                    <span
                      className={`text-sm flex-shrink-0 ${
                        isStl ? 'text-sky-700' : 'text-[#64748B]'
                      }`}
                    >
                      <AppIcon
                        name={fileIconName(f.name)}
                        className="h-5 w-5"
                      />
                    </span>
                    <div className="flex-1 min-w-0">
                      <p
                        className={`text-[12px] truncate ${
                          isStl ? 'text-sky-700 font-mono' : 'text-[#1F2937]'
                        }`}
                      >
                        {f.name}
                      </p>
                      {f.size && (
                        <p className="text-[10px] text-[#6B7280] font-mono">
                          {f.size}
                        </p>
                      )}
                    </div>
                    <VisibilityBadge
                      visibility={f.visibility}
                      onChange={() => toggleFileVisibility(s.label, f.name)}
                    />
                    {isStl && (
                      <span className="text-[10px] text-sky-700 font-mono bg-sky-400/10 px-1.5 py-0.5 rounded-sm border border-sky-400/20">
                        STL
                      </span>
                    )}
                    <button
                      aria-label={`Descarregar ${f.name}`}
                      title={`Descarregar ${f.name}`}
                      className="text-[var(--muted)] hover:text-[var(--gold-ink)] transition-colors flex-shrink-0"
                    >
                      <AppIcon name="download" className="h-4 w-4" />
                    </button>
                  </div>
                )
              })}
              <button className="text-[11px] text-[#64748B] hover:text-[#C9A227] transition-colors flex items-center gap-1 mt-1">
                <AppIcon name="plus" className="h-4 w-4" /> Adicionar ficheiro
              </button>
            </div>
          )}
        </div>
      ))}
    </div>
  )
}

// ─── Main Detail Component ────────────────────────────────────────────────────

interface Props {
  workId: string
  onBack: () => void
  userRole: UserRole
  currentUser: User
  collaboratorView?: 'inicio' | 'disponiveis' | 'meus' | 'prazos'
}

export default function TrabalhoDetalhe({
  workId,
  onBack,
  userRole,
  currentUser,
  collaboratorView,
}: Props) {
  useMockWorkState()
  const isNumericId = /^\d+$/.test(workId)
  const [real, setReal] = useState<WorkOrder>()
  const [erroReal, setErroReal] = useState('')
  const [apiEvents, setApiEvents] = useState<TimelineEvent[]>([])
  const [versao, setVersao] = useState(0)
  const recarregar = () => setVersao((v) => v + 1)

  useEffect(() => {
    if (!isNumericId) return
    let atual = true
    pedido<TrabalhoApi>('GET', `/trabalhos/${workId}`)
      .then(async (trabalho) => {
        const convertido = paraWorkOrder(trabalho)
        let eventos: TimelineEvent[] = []
        try {
          const ordem = await pedido<OrdemApi>(
            'GET',
            `/ordens/${convertido.ordemId}`,
          )
          eventos = paraHistorico(ordem)
        } catch {
          // sem histórico, o resto do trabalho mostra-se na mesma
        }
        if (!atual) return
        setReal(convertido)
        setApiEvents(eventos)
        setErroReal('')
      })
      .catch((erro) => {
        if (atual)
          setErroReal(
            erro instanceof Error ? erro.message : 'Erro ao carregar trabalho.',
          )
      })
    return () => {
      atual = false
    }
  }, [isNumericId, workId, versao])

  const work = isNumericId
    ? real?.id === workId
      ? real
      : undefined
    : WORK_ORDERS.find((trabalho) => trabalho.id === workId)

  const setWork = (updater: (previous: WorkOrder) => WorkOrder) =>
    work?.ordemId ? setReal(updater(work)) : updateMockWork(workId, updater)

  const [activeTab, setActiveTab] = useState('processo')
  const [modal, setModal] = useState<
    'accept' | 'assume' | 'complete' | 'reopen' | 'edit' | null
  >(null)
  const [standbyWarningDismissed, setStandbyWarningDismissed] = useState(false)
  const { show, ToastEl } = useToast()

  if (!work) return <ErrorState message={erroReal || 'A carregar trabalho…'} />

  const days = work.prazo
    ? Math.ceil((new Date(work.prazo).getTime() - Date.now()) / 86400000)
    : 0
  const isLate = Boolean(work.prazo) && work.status !== 'concluido' && days < 0
  const isInternalManager = userRole === 'admin'
  const collaboratorCanAssume =
    userRole === 'colaborador' &&
    collaboratorView === 'disponiveis' &&
    isMockWorkClaimable(work)
  const collaboratorCanComplete =
    userRole === 'colaborador' && canManageMockStep(work, currentUser)

  const tabs = [
    { id: 'processo', label: 'Processo' },
    { id: 'odontograma', label: 'Odontograma' },
    { id: 'historico', label: 'Histórico' },
    { id: 'notas', label: 'Notas' },
    { id: 'ficheiros', label: 'Ficheiros' },
  ]

  const events = (
    isNumericId ? apiEvents : TIMELINE_EVENTS.filter((e) => e.workId === workId)
  ).sort((a, b) => new Date(a.date).getTime() - new Date(b.date).getTime())

  return (
    <div className="flex-1 flex flex-col overflow-hidden">
      {ToastEl}

      {userRole !== 'colaborador' && isLate && (
        <WarningBanner
          message={`Prazo excedido em ${Math.abs(days)} dias — este trabalho necessita de atenção imediata.`}
        />
      )}
      {userRole !== 'colaborador' &&
        work.status === 'em_standby' &&
        !standbyWarningDismissed && (
          <WarningBanner
            message="Trabalho em standby — aguarda resolução antes de continuar a produção."
            onDismiss={() => setStandbyWarningDismissed(true)}
          />
        )}

      <div
        className={`flex-shrink-0 border-b ${
          isLate ? 'border-b-red-500/40' : 'border-b-[#E5E7EB]'
        }`}
      >
        <div className="flex items-center gap-3 px-7 py-3 border-b border-[#E5E7EB]">
          <button
            onClick={onBack}
            className="text-[#64748B] hover:text-[#1F2937] transition-colors text-sm flex items-center gap-1"
          >
            ← <span className="text-[12px]">Trabalhos</span>
          </button>
          <span className="text-[#9CA3AF]">/</span>
          <span className="text-[11px] font-mono text-[#C9A227]">
            {work.ref}
          </span>
        </div>
        <div className="px-7 py-4 flex items-start gap-4">
          <div className="flex-1 min-w-0">
            <div className="flex items-center gap-2 flex-wrap mb-1">
              <StatusBadge status={work.status} stage={work.etapaAtual} />
              <NatureBadge natureza={work.natureza} />
              <span className="text-[11px] font-mono text-[#64748B]">
                {work.tipoName}
              </span>
            </div>
            <h1 className="text-[20px] font-serif text-[#1F2937] leading-tight mt-1">
              {work.descricao || work.tipoName}
            </h1>
            <p className="text-[12px] text-[#64748B] mt-1">
              {work.clienteName} · {work.medico} · Identificação:{' '}
              {work.identificadorPaciente || '—'}
            </p>
          </div>
          <div className="flex items-center gap-2 flex-shrink-0 flex-wrap justify-end">
            {work.prazo && (
              <DeadlineBadge prazo={work.prazo} status={work.status} />
            )}
            {userRole === 'admin' && work.status === 'por_receber' && (
              <Btn
                variant="primary"
                size="sm"
                onClick={() => setModal('accept')}
              >
                Aceitar Trabalho
              </Btn>
            )}
            {isInternalManager &&
              work.status !== 'concluido' &&
              work.status !== 'por_receber' && (
                <>
                  <Btn size="sm" onClick={() => setModal('assume')}>
                    Assumir Etapa
                  </Btn>
                  <Btn size="sm" onClick={() => setModal('complete')}>
                    Concluir Etapa
                  </Btn>
                </>
              )}
            {collaboratorCanAssume && work.status !== 'concluido' && (
              <Btn size="sm" onClick={() => setModal('assume')}>
                Assumir Etapa
              </Btn>
            )}
            {collaboratorCanComplete && work.status !== 'concluido' && (
              <Btn size="sm" onClick={() => setModal('complete')}>
                Concluir Etapa
              </Btn>
            )}
            {userRole === 'admin' && (
              <>
                {work.status === 'concluido' && (
                  <Btn
                    size="sm"
                    variant="primary"
                    onClick={() => setModal('reopen')}
                  >
                    Reabrir Trabalho
                  </Btn>
                )}
                <Btn size="sm" variant="ghost" onClick={() => setModal('edit')}>
                  Editar
                </Btn>
              </>
            )}
          </div>
        </div>
      </div>

      <div className="flex-1 overflow-hidden flex">
        <div className="flex-1 flex flex-col overflow-hidden">
          <div className="flex items-center border-b border-[#E5E7EB] px-7 flex-shrink-0 overflow-x-auto">
            {tabs.map((t) => (
              <button
                key={t.id}
                onClick={() => setActiveTab(t.id)}
                className={`px-4 py-3 text-[12px] font-medium whitespace-nowrap border-b-2 transition-colors ${
                  activeTab === t.id
                    ? 'border-[#C9A227] text-[#C9A227]'
                    : 'border-transparent text-[#64748B] hover:text-[#1F2937]'
                }`}
              >
                {t.label}
              </button>
            ))}
          </div>

          <div className="flex-1 overflow-y-auto p-7">
            {activeTab === 'processo' && (
              <div className="max-w-2xl space-y-0">
                {work.steps.map((step, i) => (
                  <ProcessStep
                    key={step.id}
                    step={step}
                    isLast={i === work.steps.length - 1}
                  />
                ))}
              </div>
            )}

            {activeTab === 'odontograma' && (
              <div className="max-w-5xl overflow-x-auto pb-2">
                <Odontogram selected={work.dentes} readOnly />
              </div>
            )}

            {activeTab === 'historico' && (
              <div className="max-w-5xl space-y-0">
                {events.length === 0 ? (
                  <p className="text-[12px] text-[#6B7280]">
                    Sem eventos registados.
                  </p>
                ) : (
                  <OrderTimeline events={events} />
                )}
              </div>
            )}

            {activeTab === 'notas' && (
              <div className="max-w-xl">
                <NotesSection
                  workId={work.id}
                  isRealWork={isNumericId}
                  userRole={userRole}
                  author={currentUser.name}
                />
              </div>
            )}
            {activeTab === 'ficheiros' && (
              <div className="max-w-xl">
                <FilesSection natureza={work.natureza} />
              </div>
            )}
          </div>
        </div>

        <div className="w-72 flex-shrink-0 border-l border-[#E5E7EB] overflow-y-auto">
          <div className="p-5 space-y-5">
            <div className="space-y-3">
              <SectionTitle>Dados do Trabalho</SectionTitle>
              <Field label="Cliente" value={work.clienteName} />
              <Field label="Médico responsável" value={work.medico} />
              <Field label="Requisitado por" value={work.requisitadoPor} />
              <Field
                label="Identificação"
                value={work.identificadorPaciente || '—'}
                mono
              />
              <Field
                label="Sexo / Idade"
                value={`${
                  work.sexo === 'M'
                    ? 'Masculino'
                    : work.sexo === 'F'
                      ? 'Feminino'
                      : 'Não indicado'
                } · ${work.idade != null ? `${work.idade} anos` : '—'}`}
              />
            </div>

            <GoldDivider />

            <div className="space-y-3">
              <SectionTitle>Especificações Técnicas</SectionTitle>
              <Field label="Tipo de trabalho" value={work.tipoName} />
              <Field
                label="Natureza"
                value={<NatureBadge natureza={work.natureza} />}
              />
              <Field label="Cor" value={work.cor || '—'} mono />
            </div>

            <GoldDivider />

            <div className="space-y-3">
              <SectionTitle>Datas</SectionTitle>
              <Field
                label="Prazo de entrega"
                value={
                  work.prazo ? (
                    <DeadlineBadge prazo={work.prazo} status={work.status} />
                  ) : (
                    '—'
                  )
                }
              />
              <Field
                label="Próxima consulta"
                value={
                  work.proximaConsulta
                    ? new Date(work.proximaConsulta).toLocaleDateString('pt-PT')
                    : '—'
                }
              />
              <Field
                label="Criado em"
                value={
                  work.criadoEm
                    ? new Date(work.criadoEm).toLocaleDateString('pt-PT')
                    : '—'
                }
              />
            </div>

            <GoldDivider />

            <div className="space-y-2">
              <SectionTitle>Responsável</SectionTitle>
              {work.responsavelName ? (
                <div className="flex items-center gap-2">
                  <Avatar name={work.responsavelName} size="sm" />
                  <div>
                    <p className="text-[12px] text-[#1F2937]">
                      {work.responsavelName}
                    </p>
                    <p className="text-[10px] text-[#64748B] font-mono">
                      Etapa: {work.etapaAtual || '—'}
                    </p>
                  </div>
                </div>
              ) : (
                <p className="text-[12px] text-[#6B7280]">Não atribuído</p>
              )}
            </div>

            <GoldDivider />
            <div>
              <SectionTitle>Instruções Clínicas</SectionTitle>
              <p className="text-[12px] text-[#475569] leading-relaxed">
                {work.descricao || 'Sem instruções adicionais.'}
              </p>
            </div>

            <GoldDivider />
            <div>
              <SectionTitle>Ficheiros</SectionTitle>
              <Btn
                size="sm"
                variant="ghost"
                onClick={() => setActiveTab('ficheiros')}
              >
                Consultar ficheiros
              </Btn>
            </div>
          </div>
        </div>
      </div>

      {modal === 'accept' && (
        <AcceptWorkModal
          work={work}
          onClose={() => setModal(null)}
          onAccept={async (prazo) => {
            if (isNumericId) {
              await pedido('POST', `/ordens/${work.ordemId}/aceitar`, {
                prazo_entrega: prazo,
              })
              recarregar()
            } else {
              setWork((prev) => ({ ...prev, prazo, status: 'em_producao' }))
            }
            show('Trabalho aceite com sucesso')
          }}
        />
      )}
      {modal === 'assume' && (
        <AssumeStepModal
          work={work}
          currentUser={currentUser}
          onClose={() => setModal(null)}
          onAssume={async (stepId) => {
            try {
              if (isNumericId) {
                await pedido('POST', `/etapas-trabalho/${stepId}/assumir`)
                recarregar()
              } else {
                claimMockStep(work.id, currentUser, stepId)
              }
              show('Etapa assumida')
            } catch (error) {
              show(
                error instanceof Error
                  ? error.message
                  : 'Não foi possível assumir a etapa.',
                'error',
              )
              throw error
            }
          }}
        />
      )}
      {modal === 'complete' && (
        <StepCompletion
          work={work}
          user={currentUser}
          onClose={() => setModal(null)}
          onDone={() => {
            setModal(null)
            recarregar()
            show('Etapa atualizada com sucesso')
          }}
        />
      )}
      {modal === 'reopen' && (
        <ReopenWorkModal
          work={work}
          onClose={() => setModal(null)}
          onReopen={async (prazo, stepIds, reason) => {
            if (isNumericId) {
              await pedido('POST', `/trabalhos/${work.id}/reabrir`, {
                motivo: reason,
                prazo_entrega: prazo,
                etapas: stepIds.map((id) => Number(id)),
              })
              recarregar()
            } else {
              const firstReopenedStep = work.steps.find((step) =>
                stepIds.includes(step.id),
              )
              setWork((prev) => ({
                ...prev,
                prazo,
                status: 'em_producao',
                etapaAtual: firstReopenedStep?.name ?? prev.etapaAtual,
                responsavelId: undefined,
                responsavelName: undefined,
                steps: prev.steps.map((step) =>
                  stepIds.includes(step.id)
                    ? {
                        ...step,
                        status: 'nao_iniciado',
                        collaboratorId: undefined,
                        collaboratorName: undefined,
                        startedAt: undefined,
                        completedAt: undefined,
                        standbyReason: undefined,
                      }
                    : step,
                ),
              }))
            }
            show('Trabalho reaberto e etapas reiniciadas')
          }}
        />
      )}
      {modal === 'edit' && (
        <EditWorkModal
          work={work}
          onClose={() => setModal(null)}
          onSave={async (metadata) => {
            await guardarEdicao(work, metadata)
            recarregar()
            setModal(null)
            show('Dados do trabalho atualizados')
          }}
        />
      )}
    </div>
  )
}
