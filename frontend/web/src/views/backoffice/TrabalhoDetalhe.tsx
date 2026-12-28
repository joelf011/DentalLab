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
import { CartaoNota, FormularioNota } from '../../components/Notas'
import DenteOdontograma from '../../components/DenteOdontograma'
import ClientConversation from '../../components/ClientConversation'
import { Erro } from '../../formularios'
import { AppIcon } from '../../components/icons'
import OrderTimeline from '../../components/OrderTimeline'
import { useEffect, useState } from 'react'
import {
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
  LoadingState,
} from '../../components/ui'
import StepCompletion from '../../components/StepCompletion'
import {
  emProducao,
  estadoAoRetomar,
  etapaAtual,
  podeConcluirEtapa,
} from '../../workflow'
import EditWorkModal from '../../components/EditWorkModal'

// ─── Odontogram ───────────────────────────────────────────────────────────────

const FDI_TEETH = {
  upperRight: [18, 17, 16, 15, 14, 13, 12, 11],
  upperLeft: [21, 22, 23, 24, 25, 26, 27, 28],
  lowerLeft: [31, 32, 33, 34, 35, 36, 37, 38],
  lowerRight: [48, 47, 46, 45, 44, 43, 42, 41],
}

function OdontogramRow({
  teeth,
  selected,
}: {
  teeth: number[]
  selected: number[]
}) {
  return (
    <div className="flex flex-1 justify-center gap-1">
      {teeth.map((n) => (
        <DenteOdontograma
          key={n}
          numero={n}
          selecionado={selected.includes(n)}
          laboratorio
        />
      ))}
    </div>
  )
}

function Odontogram({ selected }: { selected: number[] }) {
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
        <OdontogramRow teeth={FDI_TEETH.upperRight} selected={selected} />
        <div className="w-px bg-[#E5E7EB] self-stretch mx-1" />
        <OdontogramRow teeth={FDI_TEETH.upperLeft} selected={selected} />
      </div>
      <div className="h-px bg-[#E5E7EB] my-3" />
      <div className="flex justify-center gap-1">
        <OdontogramRow teeth={FDI_TEETH.lowerRight} selected={selected} />
        <div className="w-px bg-[#E5E7EB] self-stretch mx-1" />
        <OdontogramRow teeth={FDI_TEETH.lowerLeft} selected={selected} />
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

// Uma nota ligada a uma etapa: a de transição (escrita ao concluir a etapa, para quem faz a seguinte)
// ou a de uma fotografia tirada nessa etapa (pela app). As fotografias aparecem em miniatura.
function NotaDaEtapa({
  nota,
  titulo,
  ficheiros,
}: {
  nota: ComentarioApi
  titulo: string
  ficheiros: FicheiroApi[]
}) {
  return (
    <div className="mt-2 px-3 py-2 rounded-md border border-[var(--line)] bg-[var(--surface)]">
      <p className="text-[10px] font-mono uppercase tracking-wider text-[var(--muted)]">
        {titulo} · {nota.autor} ·{' '}
        {new Date(nota.data_criacao).toLocaleString('pt-PT', {
          day: '2-digit',
          month: '2-digit',
          hour: '2-digit',
          minute: '2-digit',
        })}
      </p>
      <div className="mt-1 text-[var(--ink)]">
        <TextoDaNota
          texto={nota.conteudo}
          ficheiros={ficheiros}
          notaId={nota.id}
        />
      </div>
    </div>
  )
}

function ProcessStep({
  step,
  isLast,
  atual,
  emEspera,
  notas,
  notasAnteriores,
  ficheiros,
}: {
  step: WorkOrderStep
  isLast: boolean
  atual: boolean
  emEspera: boolean
  notas: ComentarioApi[] // as notas ligadas a esta etapa (de transição ou de fotografias)
  notasAnteriores: ComentarioApi[] // na etapa atual: as da etapa anterior
  ficheiros: FicheiroApi[] // os ficheiros internos do trabalho (as fotografias das notas)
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
        ? 'border-orange-500 bg-orange-50 dark-warning-panel'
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
            <AppIcon name="check" className="h-3.5 w-3.5 text-emerald-700" />
          ) : atual && emEspera ? (
            <AppIcon
              name="pause"
              className="h-3.5 w-3.5 text-orange-700 dark-warning-text"
            />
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
                  ? 'border-orange-500 bg-orange-50 dark-warning-panel'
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
                  emEspera
                    ? 'text-orange-700 dark-warning-text'
                    : 'text-[var(--gold-ink)]'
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
          <div className="mt-2 px-3 py-2 bg-orange-400/8 border border-orange-400/20 rounded-sm dark-warning-panel">
            <p className="text-[11px] text-[var(--badge-standby-text)] dark-warning-text italic">
              Motivo: {step.standbyReason}
            </p>
          </div>
        )}
        {atual &&
          notasAnteriores.map((nota) => (
            <NotaDaEtapa
              key={nota.id}
              nota={nota}
              titulo={`Nota da etapa anterior (${nota.etapa})`}
              ficheiros={ficheiros}
            />
          ))}
        {notas.map((nota) => (
          <NotaDaEtapa
            key={nota.id}
            nota={nota}
            titulo="Nota da etapa"
            ficheiros={ficheiros}
          />
        ))}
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
            <p className="text-[10px] text-[#64748B] font-mono mt-0.5 flex items-center gap-1 flex-wrap">
              {work.steps.length} etapa{work.steps.length === 1 ? '' : 's'}
              {work.steps.length > 0 && (
                <>
                  {` · ${work.steps[0].name}`}
                  <AppIcon name="arrow-right" className="h-3 w-3" />
                  {work.steps[work.steps.length - 1].name}
                </>
              )}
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
        <div className="px-4 py-3 bg-amber-400/10 border border-amber-400/25 rounded-sm dark-warning-panel">
          <p className="text-[11px] text-amber-800 dark-warning-text">
            O trabalho regressará à produção e as etapas selecionadas serão
            reiniciadas sem eliminar o histórico existente.
          </p>
        </div>

        <div className="space-y-2">
          <SectionTitle>Etapas a reabrir</SectionTitle>
          <div className="max-h-48 overflow-y-auto border border-[#E5E7EB] rounded-sm divide-y divide-[#E5E7EB] dark-divide">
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
  // Só se pode assumir a etapa atual (a primeira por concluir), se ainda não começou:
  // as seguintes só começam depois dela (a BD recusa)
  const etapaAtual = work.steps.find((s) => s.status !== 'concluida')
  const availableSteps = etapaAtual && !etapaAtual.startedAt ? [etapaAtual] : []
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
  userRole,
  quemSou,
}: {
  trabalhoId: string
  ordemId: number
  userRole: UserRole
  quemSou: { id: string; admin: boolean }
}) {
  const [tab, setTab] = useState<'clinica' | 'interna'>('clinica')
  // Os dois separadores ficam carregados (só um à vista), para mostrarem o número de notas
  const [totalClinica, setTotalClinica] = useState<number | null>(null)
  const [totalInternas, setTotalInternas] = useState<number | null>(null)
  const separadores = [
    {
      id: 'clinica',
      label: 'Conversa com a clínica',
      icon: 'eye',
      total: totalClinica,
    },
    {
      id: 'interna',
      label: 'Notas internas',
      icon: 'lock',
      total: totalInternas,
    },
  ] as const
  return (
    <div className="space-y-4">
      <div className="flex items-center gap-1 border-b border-[var(--line)]">
        {separadores.map((t) => (
          <button
            key={t.id}
            onClick={() => setTab(t.id)}
            className={`px-4 py-3 text-[12px] font-medium border-b-2 transition-colors whitespace-nowrap ${
              tab === t.id
                ? 'border-[#C9A227] text-[#C9A227]'
                : 'border-transparent text-[var(--muted)] hover:text-[var(--ink)]'
            }`}
          >
            <AppIcon
              name={t.icon}
              className="inline-block align-middle mr-1.5 h-3.5 w-3.5"
            />
            {t.label}
            {t.total !== null && (
              <span className="ml-1.5 text-[10px] font-mono opacity-70">
                ({t.total})
              </span>
            )}
          </button>
        ))}
      </div>
      <div className={tab === 'clinica' ? '' : 'hidden'}>
        <ClientConversation
          ordemId={ordemId}
          lado="laboratorio"
          onTotal={setTotalClinica}
          quemSou={quemSou}
        />
      </div>
      <div className={tab === 'interna' ? '' : 'hidden'}>
        <NotasInternas
          trabalhoId={trabalhoId}
          podeEscrever={userRole === 'admin' || userRole === 'colaborador'}
          onTotal={setTotalInternas}
          quemSou={quemSou}
        />
      </div>
    </div>
  )
}

// As notas internas do trabalho (GET e POST /trabalhos/:id/notas): só o laboratório as vê.
// Os anexos ficam como ficheiros internos do trabalho.
function NotasInternas({
  trabalhoId,
  podeEscrever,
  onTotal,
  quemSou,
}: {
  trabalhoId: string
  podeEscrever: boolean
  onTotal: (total: number) => void
  quemSou: { id: string; admin: boolean }
}) {
  const [notas, setNotas] = useState<ComentarioApi[]>([])
  const [ficheiros, setFicheiros] = useState<FicheiroApi[]>([])
  const [versao, setVersao] = useState(0)
  const [erro, setErro] = useState('')

  // As notas e os ficheiros internos do trabalho (para os anexos serem links)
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
        onTotal(lista.length)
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
  }, [trabalhoId, versao, onTotal])

  // Primeiro os anexos (POST /trabalhos/:id/ficheiros), depois a nota com os nomes dos que foram
  async function guardar(texto: string, anexos: File[]) {
    const { enviados, ids, erros } = await enviarAnexos(
      `/trabalhos/${trabalhoId}/ficheiros`,
      anexos,
    )
    const conteudo = textoComAnexos(texto, enviados)
    if (conteudo)
      await pedido('POST', `/trabalhos/${trabalhoId}/notas`, {
        conteudo,
        ficheiros: ids,
      })
    setVersao((v) => v + 1)
    return erros
  }

  // Apaga a nota e os seus anexos (DELETE /comentarios/:id): quem a escreveu, ou o Administrador
  async function apagar(nota: ComentarioApi) {
    await pedido('DELETE', `/comentarios/${nota.id}`)
    setVersao((v) => v + 1)
  }
  const podeApagar = (nota: ComentarioApi) =>
    quemSou.admin || String(nota.utilizador_id) === quemSou.id

  return (
    <section className="space-y-4">
      <p className="text-[12px] text-[var(--muted)]">
        Só o laboratório vê estas notas e os seus anexos.
      </p>
      <Erro texto={erro} />
      <div className="space-y-3">
        {notas.length === 0 && !erro && (
          <p className="text-[13px] text-[var(--muted)] py-3">
            Ainda não existem notas internas.
          </p>
        )}
        {notas.map((nota) => (
          <CartaoNota
            key={nota.id}
            notaId={nota.id}
            onApagar={podeApagar(nota) ? () => apagar(nota) : undefined}
            etiqueta={nota.etapa ? `Etapa · ${nota.etapa}` : undefined}
            autor={nota.autor}
            data={nota.data_criacao}
            texto={nota.conteudo}
            ficheiros={ficheiros}
          />
        ))}
      </div>
      {podeEscrever && (
        <FormularioNota
          id={`nota-interna-${trabalhoId}`}
          rotulo="Adicionar nota interna"
          placeholder="Escreva uma nota para o laboratório…"
          aviso="Só o laboratório vê esta nota. Os anexos ficam nos Ficheiros internos do trabalho."
          sucesso="Nota guardada."
          onEnviar={guardar}
        />
      )}
    </section>
  )
}

// ─── Files Section ────────────────────────────────────────────────────────────

// Os ficheiros do trabalho, em duas listas:
// - os da encomenda (GET /ordens/:id/ficheiros): a clínica também os vê, incluindo os anexos das notas;
// - os internos do trabalho (GET /trabalhos/:id/ficheiros): fotografias e anexos das notas internas.
function FilesSection({
  trabalhoId,
  ordemId,
  quemSou,
}: {
  trabalhoId: string
  ordemId: number
  quemSou: { id: string; admin: boolean }
}) {
  return (
    <div className="space-y-5">
      <GrupoFicheiros
        titulo="Ficheiros da encomenda"
        descricao="Enviados pela clínica ou pelo laboratório. A clínica vê esta lista."
        caminho={`/ordens/${ordemId}/ficheiros`}
        quemSou={quemSou}
      />
      <GrupoFicheiros
        titulo="Ficheiros internos do trabalho"
        descricao="Fotografias da produção e anexos das notas internas. Só o laboratório os vê."
        caminho={`/trabalhos/${trabalhoId}/ficheiros`}
        quemSou={quemSou}
      />
    </div>
  )
}

// Uma lista de ficheiros (GET caminho), com o envio de mais (POST caminho)
function GrupoFicheiros({
  titulo,
  descricao,
  caminho,
  quemSou,
}: {
  titulo: string
  descricao: string
  caminho: string
  quemSou: { id: string; admin: boolean }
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
        <ListaFicheiros
          ficheiros={ficheiros}
          vazio="Sem ficheiros."
          quemSou={quemSou}
          onApagado={() => setVersao((v) => v + 1)}
        />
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
}

export default function TrabalhoDetalhe({
  workId,
  onBack,
  userRole,
  currentUser,
}: Props) {
  const [real, setReal] = useState<WorkOrder>()
  const [erroReal, setErroReal] = useState('')
  const [apiEvents, setApiEvents] = useState<TimelineEvent[]>([])
  // As notas das etapas (notas internas ligadas a uma etapa) e os ficheiros internos
  // (para as fotografias dessas notas aparecerem em miniatura)
  const [notasDasEtapas, setNotasDasEtapas] = useState<ComentarioApi[]>([])
  const [ficheirosInternos, setFicheirosInternos] = useState<FicheiroApi[]>([])
  const [versao, setVersao] = useState(0)
  const recarregar = () => setVersao((v) => v + 1)

  useEffect(() => {
    let atual = true
    // O trabalho aparece logo que chega; o histórico (da encomenda) vem a seguir
    pedido<TrabalhoApi>('GET', `/trabalhos/${workId}`)
      .then((trabalho) => {
        if (!atual) return
        const convertido = paraWorkOrder(trabalho)
        setReal(convertido)
        setErroReal('')
        Promise.all([
          pedido<ComentarioApi[]>('GET', `/trabalhos/${workId}/notas`),
          pedido<FicheiroApi[]>('GET', `/trabalhos/${workId}/ficheiros`),
        ])
          .then(([lista, ficheiros]) => {
            if (!atual) return
            setNotasDasEtapas(
              lista.filter((nota) => nota.etapa_trabalho_id !== null),
            )
            setFicheirosInternos(ficheiros)
          })
          .catch(() => {
            // Sem as notas, o processo mostra-se na mesma
          })
        pedido<OrdemApi>('GET', `/ordens/${convertido.ordemId}`)
          .then((ordem) => {
            if (atual) setApiEvents(paraHistorico(ordem))
          })
          .catch(() => {
            // sem histórico, o resto do trabalho mostra-se na mesma
          })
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
  }, [workId, versao])

  // Enquanto o trabalho pedido não chega, não se mostra o anterior
  const work = real?.id === workId ? real : undefined

  const [activeTab, setActiveTab] = useState('processo')
  const [modal, setModal] = useState<
    'accept' | 'assume' | 'complete' | 'reopen' | 'edit' | null
  >(null)
  const [standbyWarningDismissed, setStandbyWarningDismissed] = useState(false)
  // true enquanto se espera pela API ao iniciar ou retomar (evita o duplo clique)
  const [aEnviar, setAEnviar] = useState(false)
  const { show, ToastEl } = useToast()

  // Enquanto carrega, mostra "A carregar..." (o ErrorState tem sempre o título "Erro ao carregar")
  if (!work)
    return erroReal ? <ErrorState message={erroReal} /> : <LoadingState />

  // Dias até ao prazo: vem da API (calculado na BD, no dia de Portugal)
  const days = work.diasParaPrazo ?? 0
  const isLate = Boolean(work.prazo) && work.status !== 'concluido' && days < 0
  // Os avisos de prazo excedido e de standby (o Administrador e o colaborador veem-nos)
  const showLateWarning = isLate
  const showStandbyWarning =
    work.status === 'em_standby' && !standbyWarningDismissed
  const isInternalManager = userRole === 'admin'
  // O colaborador segue as mesmas regras da app:
  // - Assumir: a etapa atual ainda não é de ninguém;
  // - Iniciar: a etapa atual foi-lhe atribuída mas ainda não começou;
  // - Concluir: a etapa atual é dele e já começou.
  const etapa = etapaAtual(work)
  const colaborador = userRole === 'colaborador'
  const collaboratorCanAssume =
    colaborador && emProducao(work) && !!etapa && !etapa.collaboratorId
  const collaboratorCanStart =
    colaborador &&
    emProducao(work) &&
    etapa?.collaboratorId === currentUser.id &&
    !etapa.startedAt
  const collaboratorCanComplete =
    colaborador &&
    emProducao(work) &&
    !!etapa?.startedAt &&
    podeConcluirEtapa(work, currentUser)
  // Retomar um trabalho em espera: o Administrador e o colaborador
  const podeRetomar = work.estadoOrdem === 'Em espera'

  // Iniciar a etapa atribuída: POST /etapas-trabalho/:id/assumir (fica iniciada por quem pede)
  const iniciar = async () => {
    if (!etapa || aEnviar) return
    setAEnviar(true)
    try {
      await pedido('POST', `/etapas-trabalho/${etapa.id}/assumir`)
      recarregar()
      show('Etapa iniciada')
    } catch (causa) {
      show(
        causa instanceof Error
          ? causa.message
          : 'Não foi possível iniciar a etapa.',
        'error',
      )
    } finally {
      setAEnviar(false)
    }
  }

  // Retomar: a ordem sai de "Em espera" (POST /ordens/:id/estado)
  const retomar = async () => {
    if (aEnviar) return
    setAEnviar(true)
    try {
      await pedido('POST', `/ordens/${work.ordemId}/estado`, {
        estado: estadoAoRetomar(work),
      })
      recarregar()
      show('Trabalho retomado')
    } catch (causa) {
      show(
        causa instanceof Error
          ? causa.message
          : 'Não foi possível retomar o trabalho.',
        'error',
      )
    } finally {
      setAEnviar(false)
    }
  }

  const tabs = [
    { id: 'processo', label: 'Processo' },
    { id: 'odontograma', label: 'Odontograma' },
    { id: 'historico', label: 'Histórico' },
    { id: 'notas', label: 'Notas' },
    { id: 'ficheiros', label: 'Ficheiros' },
  ]

  const events = [...apiEvents].sort(
    (a, b) => new Date(a.date).getTime() - new Date(b.date).getTime(),
  )

  return (
    <div className="flex-1 flex flex-col overflow-hidden">
      {ToastEl}

      {(showLateWarning || showStandbyWarning) && (
        <div className="dark-notices">
          {showLateWarning && (
            <WarningBanner
              tone="error"
              message={`Prazo excedido em ${Math.abs(days)} dias — este trabalho necessita de atenção imediata.`}
            />
          )}
          {showStandbyWarning && (
            <WarningBanner
              tone="warning"
              message="Trabalho em standby — aguarda resolução antes de continuar a produção."
              onDismiss={() => setStandbyWarningDismissed(true)}
            />
          )}
        </div>
      )}

      <div
        className={`flex-shrink-0 border-b ${
          isLate ? 'border-b-red-500/40 dark-error-line' : 'border-b-[#E5E7EB]'
        }`}
      >
        <div className="flex items-center gap-3 px-4 md:px-7 py-3 border-b border-[#E5E7EB]">
          <button
            onClick={onBack}
            className="text-[#64748B] hover:text-[#1F2937] transition-colors flex items-center gap-1.5"
          >
            <AppIcon name="arrow-left" className="h-3.5 w-3.5" />
            <span className="text-[12px]">Trabalhos</span>
          </button>
          <span className="text-[#9CA3AF]">/</span>
          <span className="text-[11px] font-mono text-[#C9A227]">
            {work.ref}
          </span>
        </div>
        {/* No telemóvel, os botões ficam por baixo do título */}
        <div className="px-4 md:px-7 py-4 flex flex-col sm:flex-row sm:items-start gap-4">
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
          <div className="flex items-center gap-2 flex-shrink-0 flex-wrap sm:justify-end">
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
                  <Btn
                    size="sm"
                    variant="primary"
                    onClick={() => setModal('assume')}
                  >
                    Assumir Etapa
                  </Btn>
                  <Btn
                    size="sm"
                    variant="sucesso"
                    onClick={() => setModal('complete')}
                  >
                    Concluir Etapa
                  </Btn>
                </>
              )}
            {podeRetomar && (
              <Btn
                size="sm"
                variant="primary"
                onClick={retomar}
                disabled={aEnviar}
              >
                Retomar
              </Btn>
            )}
            {collaboratorCanAssume && (
              <Btn
                size="sm"
                variant="primary"
                onClick={() => setModal('assume')}
              >
                Assumir Etapa
              </Btn>
            )}
            {collaboratorCanStart && (
              <Btn
                size="sm"
                variant="primary"
                onClick={iniciar}
                disabled={aEnviar}
              >
                Iniciar Etapa
              </Btn>
            )}
            {collaboratorCanComplete && (
              <Btn
                size="sm"
                variant="sucesso"
                onClick={() => setModal('complete')}
              >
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

      {/* Abaixo de 768px, o processo e os dados do trabalho ficam um por baixo do outro */}
      <div className="flex-1 overflow-y-auto md:overflow-hidden flex flex-col md:flex-row">
        <div className="flex flex-col min-w-0 md:flex-1 md:overflow-hidden">
          <div className="flex items-center border-b border-[#E5E7EB] px-4 md:px-7 flex-shrink-0 overflow-x-auto">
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

          <div className="p-4 md:p-7 md:flex-1 md:overflow-y-auto">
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
                    ficheiros={ficheirosInternos}
                    notas={notasDasEtapas.filter(
                      (n) => String(n.etapa_trabalho_id) === step.id,
                    )}
                    notasAnteriores={
                      i > 0
                        ? notasDasEtapas.filter(
                            (n) =>
                              String(n.etapa_trabalho_id) ===
                              work.steps[i - 1].id,
                          )
                        : []
                    }
                  />
                ))}
              </div>
            )}

            {activeTab === 'odontograma' && (
              <div className="max-w-5xl overflow-x-auto pb-2">
                <Odontogram selected={work.dentes} />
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
              <div className="max-w-3xl">
                <NotesSection
                  trabalhoId={work.id}
                  ordemId={Number(work.ordemId)}
                  userRole={userRole}
                  quemSou={{
                    id: currentUser.id,
                    admin: userRole === 'admin',
                  }}
                />
              </div>
            )}
            {activeTab === 'ficheiros' && (
              <div className="max-w-3xl">
                <FilesSection
                  trabalhoId={work.id}
                  ordemId={Number(work.ordemId)}
                  quemSou={{
                    id: currentUser.id,
                    admin: userRole === 'admin',
                  }}
                />
              </div>
            )}
          </div>
        </div>

        <div className="w-full md:w-72 flex-shrink-0 border-t md:border-t-0 md:border-l border-[#E5E7EB] md:overflow-y-auto">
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
            await pedido('POST', `/ordens/${work.ordemId}/aceitar`, {
              prazo_entrega: prazo,
            })
            recarregar()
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
              await pedido('POST', `/etapas-trabalho/${stepId}/assumir`)
              recarregar()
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
            await pedido('POST', `/trabalhos/${work.id}/reabrir`, {
              motivo: reason,
              prazo_entrega: prazo,
              etapas: stepIds.map((id) => Number(id)),
            })
            recarregar()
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
