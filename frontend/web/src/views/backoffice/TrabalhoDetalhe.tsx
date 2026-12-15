import { pedido } from '../../api'
import {
  paraHistorico,
  paraWorkOrder,
  type ComentarioApi,
  type FicheiroApi,
  type OrdemApi,
  type TrabalhoApi,
} from '../../conversoes'
import { guardarEdicao } from '../../guardarEdicao'
import { enviarAnexos, textoComAnexos } from '../../anexos'
import {
  EscolherAnexos,
  ListaFicheiros,
  TextoDaNota,
} from '../../components/Anexos'
import ClientConversation from '../../components/ClientConversation'
import { Erro } from '../../formularios'
import { AppIcon } from '../../components/icons'
import OrderTimeline from '../../components/OrderTimeline'
import { useEffect, useState } from 'react'
import {
  WORK_ORDERS,
  TIMELINE_EVENTS,
  type WorkOrder,
  type WorkOrderStep,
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
  ErrorState,
} from '../../components/ui'
import StepCompletion from '../../components/StepCompletion'
import {
  canManageMockStep,
  claimMockStep,
  isMockWorkClaimable,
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
  atual,
  emEspera,
}: {
  step: WorkOrderStep
  isLast: boolean
  atual: boolean
  emEspera: boolean
}) {
  // Três aspetos: concluída (verde), a etapa atual (destacada) e as seguintes (cinzento)
  const done = step.status === 'concluida'
  const active = step.status === 'em_execucao'
  const estadoAtual = emEspera
    ? 'Em espera'
    : active
      ? 'Em execução'
      : 'Por iniciar'
  const bola = done
    ? 'border-emerald-600 bg-emerald-50'
    : atual
      ? emEspera
        ? 'border-orange-500 bg-orange-50'
        : 'border-[var(--gold)] bg-[var(--gold-soft)]'
      : 'border-[#D1D5DB] bg-white'
  const linha = done ? 'bg-emerald-500/40' : 'bg-[#E5E7EB]'

  return (
    <div className="flex gap-4">
      <div className="flex flex-col items-center">
        <div
          className={`w-7 h-7 rounded-full border-2 flex items-center justify-center flex-shrink-0 text-[11px] font-mono ${bola}`}
        >
          {done ? (
            <span className="text-emerald-700 text-xs">✓</span>
          ) : atual && emEspera ? (
            <span className="text-orange-700 text-xs">⏸</span>
          ) : atual ? (
            <span
              className={`w-2.5 h-2.5 rounded-full bg-[var(--gold)] ${active ? 'animate-pulse' : ''}`}
            />
          ) : null}
        </div>
        {!isLast && (
          <div
            className={`w-px flex-1 mt-1 ${linha}`}
            style={{ minHeight: 24 }}
          />
        )}
      </div>
      <div
        className={`flex-1 mb-4 ${
          atual
            ? `-mt-1 px-3 py-2 rounded-md border-l-4 ${
                emEspera
                  ? 'border-orange-500 bg-orange-50'
                  : 'border-[var(--gold)] bg-[var(--gold-soft)]'
              }`
            : 'pb-1'
        }`}
      >
        <div className="flex items-start justify-between gap-2">
          <div>
            {atual && (
              <p
                className={`text-[10px] font-mono uppercase tracking-wider mb-0.5 ${
                  emEspera ? 'text-orange-700' : 'text-[var(--gold-ink)]'
                }`}
              >
                Etapa atual · {estadoAtual}
              </p>
            )}
            <p
              className={`text-[13px] font-medium ${
                done
                  ? 'text-emerald-800'
                  : atual
                    ? 'text-[#1F2937]'
                    : 'text-[#9CA3AF]'
              }`}
            >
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

// As notas do trabalho, em dois separadores:
// - "Conversa com a clínica": as mensagens da encomenda (a clínica vê-as), com anexos;
// - "Notas internas": só o laboratório as vê (GET e POST /trabalhos/:id/notas), com anexos internos.
function NotesSection({
  trabalhoId,
  ordemId,
  isRealWork,
  userRole,
}: {
  trabalhoId: string
  ordemId: number
  isRealWork: boolean
  userRole: UserRole
}) {
  const [tab, setTab] = useState<'clinica' | 'interna'>('clinica')
  if (!isRealWork)
    return <p className="text-[12px] text-[#6B7280]">Sem notas.</p>
  return (
    <div className="space-y-4">
      <div className="flex items-center gap-1 border-b border-[#E5E7EB]">
        {(
          [
            { id: 'clinica', label: 'Conversa com a clínica', icon: 'eye' },
            { id: 'interna', label: 'Notas internas', icon: 'lock' },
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
            <AppIcon
              name={t.icon}
              className="inline-block align-middle mr-1.5 h-3.5 w-3.5"
            />
            {t.label}
          </button>
        ))}
      </div>
      {tab === 'clinica' ? (
        <ClientConversation ordemId={ordemId} lado="laboratorio" />
      ) : (
        <NotasInternas
          trabalhoId={trabalhoId}
          podeEscrever={userRole === 'admin' || userRole === 'colaborador'}
        />
      )}
    </div>
  )
}

function NotasInternas({
  trabalhoId,
  podeEscrever,
}: {
  trabalhoId: string
  podeEscrever: boolean
}) {
  const [notas, setNotas] = useState<ComentarioApi[]>([])
  const [ficheiros, setFicheiros] = useState<FicheiroApi[]>([])
  const [versao, setVersao] = useState(0)
  const [texto, setTexto] = useState('')
  const [anexos, setAnexos] = useState<File[]>([])
  const [erro, setErro] = useState('')
  const [aGuardar, setAGuardar] = useState(false)

  // As notas internas e os ficheiros internos do trabalho (para os anexos serem links)
  useEffect(() => {
    let atual = true
    Promise.all([
      pedido<ComentarioApi[]>('GET', `/trabalhos/${trabalhoId}/notas`),
      pedido<FicheiroApi[]>('GET', `/trabalhos/${trabalhoId}/ficheiros`).catch(
        () => [],
      ),
    ])
      .then(([lista, internos]) => {
        if (!atual) return
        setNotas(lista)
        setFicheiros(internos)
      })
      .catch((causa) => {
        if (atual)
          setErro(
            causa instanceof Error
              ? causa.message
              : 'Não foi possível carregar as notas.',
          )
      })
    return () => {
      atual = false
    }
  }, [trabalhoId, versao])

  // Primeiro os anexos (POST /trabalhos/:id/ficheiros), depois a nota com os nomes dos que foram
  async function guardar() {
    if ((!texto.trim() && !anexos.length) || aGuardar) return
    setAGuardar(true)
    setErro('')
    try {
      const { enviados, erros } = await enviarAnexos(
        `/trabalhos/${trabalhoId}/ficheiros`,
        anexos,
      )
      const conteudo = textoComAnexos(texto.trim(), enviados)
      if (conteudo)
        await pedido('POST', `/trabalhos/${trabalhoId}/notas`, { conteudo })
      setTexto('')
      setAnexos([])
      setErro(erros.join(' '))
      setVersao((v) => v + 1)
    } catch (causa) {
      setErro(
        causa instanceof Error
          ? causa.message
          : 'Não foi possível guardar a nota.',
      )
    } finally {
      setAGuardar(false)
    }
  }

  return (
    <div className="space-y-3">
      <p className="text-[12px] text-[#64748B]">
        Só o laboratório vê estas notas e os seus anexos.
      </p>
      {notas.length === 0 ? (
        <p className="text-[12px] text-[#6B7280] py-2">Sem notas internas.</p>
      ) : (
        notas.map((nota) => (
          <div
            key={nota.id}
            className="p-3.5 rounded-sm border bg-[#FFFFFF] border-[#E5E7EB]"
          >
            <TextoDaNota texto={nota.conteudo} ficheiros={ficheiros} />
            <div className="flex items-center gap-2 mt-2.5">
              <Avatar name={nota.autor} size="xs" />
              <span className="text-[10px] text-[#64748B] font-mono">
                {nota.autor} ·{' '}
                {new Date(nota.data_criacao).toLocaleDateString('pt-PT', {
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
      {podeEscrever && (
        <div className="space-y-2.5 pt-3 border-t border-[#E5E7EB]">
          <textarea
            value={texto}
            onChange={(e) => setTexto(e.target.value)}
            placeholder="Adicionar nota interna..."
            rows={2}
            maxLength={5000}
            className="w-full px-3 py-2.5 bg-[#FFFFFF] border border-[#E5E7EB] rounded-sm text-[12px] text-[#1F2937] placeholder-[#9CA3AF] focus:border-[#C9A227]/50 focus:outline-none resize-none"
          />
          <EscolherAnexos
            anexos={anexos}
            onChange={setAnexos}
            onErro={setErro}
            disabled={aGuardar}
          />
          <Erro texto={erro} />
          <div className="flex justify-end">
            <Btn
              size="sm"
              variant="primary"
              onClick={() => void guardar()}
              disabled={(!texto.trim() && !anexos.length) || aGuardar}
            >
              {aGuardar ? 'A guardar...' : 'Guardar nota'}
            </Btn>
          </div>
        </div>
      )}
    </div>
  )
}

// ─── Files Section ────────────────────────────────────────────────────────────

// Os ficheiros do trabalho, em duas listas:
// - os da encomenda (GET /ordens/:id/ficheiros): a clínica também os vê, incluindo os anexos das notas;
// - os internos do trabalho (GET /trabalhos/:id/ficheiros): fotografias e anexos das notas internas.
function FilesSection({
  trabalhoId,
  ordemId,
  isRealWork,
}: {
  trabalhoId: string
  ordemId: number
  isRealWork: boolean
}) {
  if (!isRealWork)
    return <p className="text-[12px] text-[#6B7280]">Sem ficheiros.</p>
  return (
    <div className="space-y-5">
      <GrupoFicheiros
        titulo="Ficheiros da encomenda"
        descricao="Enviados pela clínica ou pelo laboratório. A clínica vê esta lista."
        caminho={`/ordens/${ordemId}/ficheiros`}
      />
      <GrupoFicheiros
        titulo="Ficheiros internos do trabalho"
        descricao="Fotografias da produção e anexos das notas internas. Só o laboratório os vê."
        caminho={`/trabalhos/${trabalhoId}/ficheiros`}
      />
    </div>
  )
}

// Uma lista de ficheiros (GET caminho), com o envio de mais (POST caminho)
function GrupoFicheiros({
  titulo,
  descricao,
  caminho,
}: {
  titulo: string
  descricao: string
  caminho: string
}) {
  const [ficheiros, setFicheiros] = useState<FicheiroApi[] | null>(null)
  const [versao, setVersao] = useState(0)
  const [anexos, setAnexos] = useState<File[]>([])
  const [erro, setErro] = useState('')
  const [aEnviar, setAEnviar] = useState(false)

  useEffect(() => {
    let atual = true
    pedido<FicheiroApi[]>('GET', caminho)
      .then((lista) => {
        if (atual) setFicheiros(lista)
      })
      .catch((causa) => {
        if (!atual) return
        setFicheiros([])
        setErro(
          causa instanceof Error
            ? causa.message
            : 'Não foi possível carregar os ficheiros.',
        )
      })
    return () => {
      atual = false
    }
  }, [caminho, versao])

  async function enviar() {
    if (!anexos.length || aEnviar) return
    setAEnviar(true)
    setErro('')
    const { erros } = await enviarAnexos(caminho, anexos)
    setAnexos([])
    setErro(erros.join(' '))
    setVersao((v) => v + 1)
    setAEnviar(false)
  }

  return (
    <section className="bg-[#FFFFFF] border border-[#E5E7EB] rounded-sm p-4 space-y-3">
      <div>
        <SectionTitle>{titulo}</SectionTitle>
        <p className="text-[11px] text-[#64748B] mt-1">{descricao}</p>
      </div>
      {ficheiros === null ? (
        <p className="text-[12px] text-[#64748B]">A carregar…</p>
      ) : (
        <ListaFicheiros ficheiros={ficheiros} vazio="Sem ficheiros." />
      )}
      <div className="pt-3 border-t border-[#E5E7EB] space-y-2">
        <EscolherAnexos
          anexos={anexos}
          onChange={setAnexos}
          onErro={setErro}
          disabled={aEnviar}
        />
        <Erro texto={erro} />
        {anexos.length > 0 && (
          <Btn
            size="sm"
            variant="primary"
            onClick={() => void enviar()}
            disabled={aEnviar}
          >
            {aEnviar ? 'A enviar...' : `Enviar ${anexos.length} ficheiro(s)`}
          </Btn>
        )}
      </div>
    </section>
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
                    atual={
                      work.status !== 'concluido' &&
                      step.id ===
                        work.steps.find((e) => e.status !== 'concluida')?.id
                    }
                    emEspera={work.estadoOrdem === 'Em espera'}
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
                  trabalhoId={work.id}
                  ordemId={Number(work.ordemId)}
                  isRealWork={isNumericId}
                  userRole={userRole}
                />
              </div>
            )}
            {activeTab === 'ficheiros' && (
              <div className="max-w-xl">
                <FilesSection
                  trabalhoId={work.id}
                  ordemId={Number(work.ordemId)}
                  isRealWork={isNumericId}
                />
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
