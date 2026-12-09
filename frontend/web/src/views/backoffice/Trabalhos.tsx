import {
  useState,
  useMemo,
  useEffect,
  useCallback,
  type FormEvent,
} from 'react'
import type { WorkOrder, WorkNature } from '../../data'
import {
  NatureBadge,
  DeadlineBadge,
  SearchInput,
  Btn,
  Pagination,
  EmptyState,
  SkeletonRow,
  Select,
  Modal,
  Input,
  Textarea,
} from '../../components/ui'
import { pedido } from '../../api'
import EstadoOrdemBadge from '../../components/EstadoOrdemBadge'
import ImprimirOrdem from '../../components/FolhaOrdem'
import {
  ESTADOS_COM_MOTIVO,
  ESTADOS_ORDEM,
  PROXIMOS_ESTADOS,
  ordemFechada,
  type EstadoOrdem,
} from '../../estados'
import {
  paraWorkOrder,
  type ClienteApi,
  type OrdemApi,
  type TipoTrabalhoApi,
  type TrabalhoApi,
} from '../../conversoes'
import {
  DEADLINE_OPTIONS,
  matchesDeadline,
  type DeadlineFilter,
} from '../../workFilters'
import EditWorkModal, {
  type EditableWorkMetadata,
} from '../../components/EditWorkModal'
import ClinicDesktopNewOrder from './ClinicDesktopNewOrder'

const PER_PAGE = 8

interface Props {
  onSelectWork: (id: string) => void
  canEdit?: boolean
}

type SortKey = 'prazo' | 'criadoEm' | 'ref' | 'status'
type SortDir = 'asc' | 'desc'

// Os 8 estados da BD (estados.ts), pela ordem em que uma ordem passa por eles
const STATUS_OPTS: { value: string; label: string }[] = [
  { value: '', label: 'Todos os estados' },
  ...ESTADOS_ORDEM.map((estado) => ({ value: estado, label: estado })),
]

// Posição do estado na lista, para ordenar a coluna "Estado"
function posicaoEstado(estado?: string) {
  return ESTADOS_ORDEM.indexOf((estado ?? '') as EstadoOrdem)
}

const NAT_OPTS: { value: string; label: string }[] = [
  { value: '', label: 'Todas' },
  { value: 'fisico', label: 'Físico' },
  { value: 'digital', label: 'Digital' },
]

function ColHeader({
  label,
  sortKey,
  currentSort,
  dir,
  onSort,
}: {
  label: string
  sortKey: SortKey
  currentSort: SortKey
  dir: SortDir
  onSort: (k: SortKey) => void
}) {
  const active = currentSort === sortKey
  return (
    <button
      onClick={() => onSort(sortKey)}
      className="flex items-center gap-1 text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider hover:text-[var(--gold)] transition-colors group"
    >
      {label}
      <span
        className={`text-[8px] ${
          active ? 'text-[var(--gold)]' : 'opacity-0 group-hover:opacity-40'
        }`}
      >
        {active && dir === 'asc' ? '↑' : '↓'}
      </span>
    </button>
  )
}

export default function Trabalhos({ onSelectWork, canEdit = false }: Props) {
  const [trabalhos, setTrabalhos] = useState<WorkOrder[]>([])
  const [clientes, setClientes] = useState<ClienteApi[]>([])
  const [tipos, setTipos] = useState<TipoTrabalhoApi[]>([])
  const [loading, setLoading] = useState(true)
  const [erro, setErro] = useState('')
  const [mudarEstado, setMudarEstado] = useState<WorkOrder | null>(null)
  const [aImprimir, setAImprimir] = useState<OrdemApi | null>(null)
  const [search, setSearch] = useState('')
  const [filterStatus, setFilterStatus] = useState('')
  const [filterNat, setFilterNat] = useState<WorkNature | ''>('')
  const [filterCliente, setFilterCliente] = useState('')
  const [filterType, setFilterType] = useState('')
  const [filterDeadline, setFilterDeadline] = useState<DeadlineFilter>('')
  const [sortKey, setSortKey] = useState<SortKey>('prazo')
  const [sortDir, setSortDir] = useState<SortDir>('asc')
  const [page, setPage] = useState(1)
  const [showFilters, setShowFilters] = useState(false)
  const [newOrderOpen, setNewOrderOpen] = useState(false)
  const [editingWork, setEditingWork] = useState<WorkOrder | null>(null)

  // GET /trabalhos: todos os trabalhos, com os dados da ordem e as etapas
  const buscarTrabalhos = useCallback(() => {
    pedido<TrabalhoApi[]>('GET', '/trabalhos')
      .then((lista) => {
        setTrabalhos(lista.map(paraWorkOrder))
        setErro('')
      })
      .catch((causa: Error) => setErro(causa.message))
      .finally(() => setLoading(false))
  }, [])

  // Imprimir a ordem do trabalho: GET /ordens/:id (a ordem com todos os seus trabalhos)
  const imprimir = (work: WorkOrder) => {
    pedido<OrdemApi>('GET', `/ordens/${work.ordemId}`)
      .then(setAImprimir)
      .catch((causa: Error) => window.alert(causa.message))
  }

  // Voltar a pedir a lista (depois de uma mudança de estado, ou ao tentar outra vez)
  const carregar = () => {
    setLoading(true)
    buscarTrabalhos()
  }

  useEffect(() => {
    buscarTrabalhos()
    // as listas dos filtros (se falharem, os filtros ficam só com "Todos")
    pedido<ClienteApi[]>('GET', '/clientes')
      .then(setClientes)
      .catch(() => setClientes([]))
    pedido<TipoTrabalhoApi[]>('GET', '/tipos-trabalho')
      .then(setTipos)
      .catch(() => setTipos([]))
  }, [buscarTrabalhos])

  const handleSort = (key: SortKey) => {
    if (sortKey === key) setSortDir((prev) => (prev === 'asc' ? 'desc' : 'asc'))
    else {
      setSortKey(key)
      setSortDir('asc')
    }
    setPage(1)
  }

  const filtered = useMemo(() => {
    let data = trabalhos
    const q = search.toLowerCase()
    if (q)
      data = data.filter(
        (w) =>
          w.ref.toLowerCase().includes(q) ||
          w.identificadorPaciente.toLowerCase().includes(q) ||
          w.clienteName.toLowerCase().includes(q) ||
          w.medico.toLowerCase().includes(q) ||
          w.tipoName.toLowerCase().includes(q) ||
          w.etapaAtual.toLowerCase().includes(q),
      )
    if (filterStatus) data = data.filter((w) => w.estadoOrdem === filterStatus)
    if (filterNat) data = data.filter((w) => w.natureza === filterNat)
    if (filterCliente) data = data.filter((w) => w.clienteId === filterCliente)
    if (filterType) data = data.filter((w) => w.tipoName === filterType)
    if (filterDeadline)
      data = data.filter((w) => matchesDeadline(w, filterDeadline))

    data = [...data].sort((a, b) => {
      let va: string | number = 0,
        vb: string | number = 0
      if (sortKey === 'prazo') {
        // sem prazo (ainda "Em avaliação"): ficam no fim
        va = a.prazo ? new Date(a.prazo).getTime() : Number.MAX_SAFE_INTEGER
        vb = b.prazo ? new Date(b.prazo).getTime() : Number.MAX_SAFE_INTEGER
      }
      if (sortKey === 'criadoEm') {
        va = new Date(a.criadoEm).getTime()
        vb = new Date(b.criadoEm).getTime()
      }
      if (sortKey === 'ref') {
        va = a.ref
        vb = b.ref
      }
      if (sortKey === 'status') {
        va = posicaoEstado(a.estadoOrdem)
        vb = posicaoEstado(b.estadoOrdem)
      }
      if (va < vb) return sortDir === 'asc' ? -1 : 1
      if (va > vb) return sortDir === 'asc' ? 1 : -1
      return 0
    })
    return data
  }, [
    search,
    filterStatus,
    filterNat,
    filterCliente,
    filterType,
    filterDeadline,
    sortKey,
    sortDir,
    trabalhos,
  ])

  if (newOrderOpen)
    return (
      <ClinicDesktopNewOrder
        admin
        onCancel={() => setNewOrderOpen(false)}
        onDone={() => {
          setNewOrderOpen(false)
          carregar()
        }}
      />
    )

  const paged = filtered.slice((page - 1) * PER_PAGE, page * PER_PAGE)
  const activeFilters = [
    filterStatus,
    filterNat,
    filterCliente,
    filterType,
    filterDeadline,
  ].filter(Boolean).length

  return (
    <div className="flex-1 flex flex-col overflow-hidden bg-[var(--background)]">
      {/* Toolbar */}
      <div className="flex items-center gap-3 px-4 md:px-7 py-4 border-b border-[var(--line)] flex-shrink-0 flex-wrap gap-y-2 bg-[var(--surface)]">
        <div className="flex-1 min-w-36 max-w-xs">
          <SearchInput
            value={search}
            onChange={(v) => {
              setSearch(v)
              setPage(1)
            }}
            placeholder="Pesquisar trabalhos..."
          />
        </div>
        <button
          onClick={() => setShowFilters((f) => !f)}
          className={`flex items-center gap-1.5 px-3 py-2 text-[12px] border rounded-sm transition-colors ${
            showFilters || activeFilters > 0
              ? 'border-[var(--gold)]/40 text-[var(--gold)] bg-[var(--gold-soft)]'
              : 'border-[var(--line)] text-[var(--muted)] hover:text-[var(--ink)] hover:border-[var(--muted)]'
          }`}
        >
          ⊟ Filtros{' '}
          {activeFilters > 0 && (
            <span className="bg-[var(--gold)] text-[var(--primary-foreground)] text-[9px] font-bold w-4 h-4 rounded-full flex items-center justify-center">
              {activeFilters}
            </span>
          )}
        </button>
        <div className="ml-auto">
          <Btn
            variant="primary"
            size="sm"
            onClick={() => setNewOrderOpen(true)}
          >
            + Nova Encomenda
          </Btn>
        </div>
      </div>

      {/* Filters */}
      {showFilters && (
        <div className="flex items-center [&>*]:w-full [&>*]:max-w-full sm:[&>*]:w-auto gap-3 px-4 md:px-7 py-3 border-b border-[var(--line)] bg-[var(--surface)] flex-shrink-0 flex-wrap gap-y-2">
          <select
            value={filterStatus}
            onChange={(e) => {
              setFilterStatus(e.target.value)
              setPage(1)
            }}
            className="px-3 py-1.5 bg-[var(--surface)] border border-[var(--input-line)] rounded-sm text-[12px] text-[var(--ink)] focus:border-[var(--gold-ink)] focus:outline-none"
          >
            {STATUS_OPTS.map((o) => (
              <option key={o.value} value={o.value}>
                {o.label}
              </option>
            ))}
          </select>
          <select
            value={filterNat}
            onChange={(e) => {
              setFilterNat(e.target.value as WorkNature | '')
              setPage(1)
            }}
            className="px-3 py-1.5 bg-[var(--surface)] border border-[var(--input-line)] rounded-sm text-[12px] text-[var(--ink)] focus:border-[var(--gold-ink)] focus:outline-none"
          >
            {NAT_OPTS.map((o) => (
              <option key={o.value} value={o.value}>
                {o.label}
              </option>
            ))}
          </select>
          <select
            value={filterCliente}
            onChange={(e) => {
              setFilterCliente(e.target.value)
              setPage(1)
            }}
            className="px-3 py-1.5 bg-[var(--surface)] border border-[var(--input-line)] rounded-sm text-[12px] text-[var(--ink)] focus:border-[var(--gold-ink)] focus:outline-none"
          >
            <option value="">Todos os clientes</option>
            {clientes.map((c) => (
              <option key={c.id} value={String(c.id)}>
                {c.nome}
              </option>
            ))}
          </select>
          <Select
            label="Tipo"
            value={filterType}
            onChange={(value) => {
              setFilterType(value)
              setPage(1)
            }}
            options={[
              { value: '', label: 'Todos os tipos' },
              ...tipos.map((type) => ({
                value: type.nome,
                label: type.nome,
              })),
            ]}
          />
          <Select
            label="Prazo"
            value={filterDeadline}
            onChange={(value) => {
              setFilterDeadline(value as DeadlineFilter)
              setPage(1)
            }}
            options={DEADLINE_OPTIONS}
          />
          {activeFilters > 0 && (
            <button
              onClick={() => {
                setFilterStatus('')
                setFilterNat('')
                setFilterCliente('')
                setFilterType('')
                setFilterDeadline('')
                setPage(1)
              }}
              className="text-[11px] text-[var(--muted)] hover:text-[var(--badge-standby-text)] transition-colors"
            >
              ✕ Limpar filtros
            </button>
          )}
          <span className="ml-auto text-[11px] text-[var(--muted)] font-mono">
            {filtered.length} resultado{filtered.length !== 1 ? 's' : ''}
          </span>
        </div>
      )}

      {/* Table */}
      <div className="flex-1 overflow-y-auto bg-[var(--background)]">
        {erro ? (
          <div className="px-4 md:px-7 py-10 space-y-3">
            <p role="alert" className="text-[13px] text-red-700">
              {erro}
            </p>
            <Btn size="sm" onClick={carregar}>
              Tentar novamente
            </Btn>
          </div>
        ) : loading ? (
          <div className="divide-y divide-[var(--line)]">
            {Array.from({ length: 6 }).map((_, i) => (
              <SkeletonRow key={i} />
            ))}
          </div>
        ) : (
          <>
            {/* Desktop header — hidden on narrow screens */}
            <div className="hidden lg:flex items-center gap-2 px-5 py-2.5 border-b border-[var(--line)] bg-[var(--surface)] sticky top-0 z-10">
              <div className="w-[110px] flex-shrink-0">
                <ColHeader
                  label="Nº"
                  sortKey="ref"
                  currentSort={sortKey}
                  dir={sortDir}
                  onSort={handleSort}
                />
              </div>
              <div className="flex-1 min-w-0 grid grid-cols-3 gap-2">
                <span className="text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider">
                  Cliente · Médico
                </span>
                <span className="text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider">
                  Identificador
                </span>
                <span className="text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider">
                  Tipo · Natureza
                </span>
              </div>
              <div className="w-[130px] flex-shrink-0 hidden lg:block">
                <span className="text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider">
                  Etapa atual
                </span>
              </div>
              <div className="w-[110px] flex-shrink-0 hidden xl:block">
                <span className="text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider">
                  Responsável
                </span>
              </div>
              <div className="w-20 flex-shrink-0">
                <ColHeader
                  label="Prazo"
                  sortKey="prazo"
                  currentSort={sortKey}
                  dir={sortDir}
                  onSort={handleSort}
                />
              </div>
              <div className="w-[130px] flex-shrink-0">
                <ColHeader
                  label="Estado"
                  sortKey="status"
                  currentSort={sortKey}
                  dir={sortDir}
                  onSort={handleSort}
                />
              </div>
              <div className="w-[90px] flex-shrink-0 hidden xl:block">
                <ColHeader
                  label="Criado"
                  sortKey="criadoEm"
                  currentSort={sortKey}
                  dir={sortDir}
                  onSort={handleSort}
                />
              </div>
              <div
                className={`${canEdit ? 'w-44' : 'w-28'} flex-shrink-0 text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider`}
              >
                Ações
              </div>
            </div>

            {paged.length === 0 ? (
              <EmptyState
                icon="⊞"
                title="Sem resultados"
                description="Nenhum trabalho corresponde aos filtros actuais. Tente ajustar a pesquisa ou filtros."
              />
            ) : (
              <>
                {/* Desktop rows */}
                <div className="hidden lg:block">
                  {paged.map((order) => (
                    <WorkRow
                      key={order.id}
                      order={order}
                      onSelect={() => onSelectWork(order.id)}
                      onEdit={canEdit ? () => setEditingWork(order) : undefined}
                      onChangeStatus={() => setMudarEstado(order)}
                      onPrint={() => imprimir(order)}
                    />
                  ))}
                </div>
                {/* Mobile cards — shown below md */}
                <div className="lg:hidden">
                  {paged.map((order) => (
                    <WorkCard
                      key={order.id}
                      order={order}
                      onSelect={() => onSelectWork(order.id)}
                      onEdit={canEdit ? () => setEditingWork(order) : undefined}
                      onChangeStatus={() => setMudarEstado(order)}
                      onPrint={() => imprimir(order)}
                    />
                  ))}
                </div>
              </>
            )}

            <Pagination
              page={page}
              total={filtered.length}
              perPage={PER_PAGE}
              onChange={setPage}
            />
          </>
        )}
      </div>

      {aImprimir && (
        <ImprimirOrdem ordem={aImprimir} onFim={() => setAImprimir(null)} />
      )}

      {mudarEstado && (
        <MudarEstadoModal
          work={mudarEstado}
          onClose={() => setMudarEstado(null)}
          onDone={() => {
            setMudarEstado(null)
            carregar()
          }}
        />
      )}

      {editingWork && (
        <EditWorkModal
          work={editingWork}
          onClose={() => setEditingWork(null)}
          nota="Paciente, médico, datas e instruções são da ordem: a alteração vale para todos os trabalhos dela."
          onSave={async (metadata: EditableWorkMetadata) => {
            try {
              await guardarEdicao(editingWork, metadata)
            } finally {
              // mesmo que um dos pedidos falhe, a lista mostra o que ficou gravado
              buscarTrabalhos()
            }
            setEditingWork(null)
          }}
        />
      )}
    </div>
  )
}

function WorkCard({
  order,
  onSelect,
  onEdit,
  onChangeStatus,
  onPrint,
}: {
  order: WorkOrder
  onSelect: () => void
  onEdit?: () => void
  onChangeStatus: () => void
  onPrint: () => void
}) {
  return (
    <div
      onClick={onSelect}
      className="flex gap-3 px-4 py-3.5 cursor-pointer bg-[var(--surface)] hover:bg-[var(--soft)] transition-colors border-b border-[var(--line)] last:border-b-0"
    >
      <div className="flex-1 min-w-0 space-y-1.5">
        <div className="flex items-center gap-2 flex-wrap">
          <span className="text-[10px] font-mono text-[var(--muted)]">
            {order.ref}
          </span>
          <EstadoOrdemBadge estado={order.estadoOrdem ?? ''} />
          <NatureBadge natureza={order.natureza} />
        </div>
        <p className="text-[13px] text-[var(--ink)] font-mono font-medium truncate">
          {order.identificadorPaciente}
        </p>
        <p className="text-[11px] text-[var(--muted)] truncate">
          {order.clienteName} · {order.medico}
        </p>
        <p className="text-[11px] text-[var(--muted)]">
          {order.tipoName} · {order.etapaAtual}
        </p>
      </div>
      <div className="flex flex-col items-end justify-between flex-shrink-0">
        {order.prazo ? (
          <DeadlineBadge prazo={order.prazo} status={order.status} />
        ) : (
          <span className="text-[10px] font-mono text-[var(--muted)]">
            Sem prazo
          </span>
        )}
        <div className="flex items-center gap-3 mt-2">
          <button
            type="button"
            onClick={(event) => {
              event.stopPropagation()
              onChangeStatus()
            }}
            className="min-h-9 text-[11px] font-semibold text-[var(--gold-ink)] hover:underline"
          >
            Estado
          </button>
          <button
            type="button"
            onClick={(event) => {
              event.stopPropagation()
              onPrint()
            }}
            className="min-h-9 text-[11px] font-semibold text-[var(--gold-ink)] hover:underline"
          >
            Imprimir
          </button>
          {onEdit && (
            <button
              type="button"
              onClick={(event) => {
                event.stopPropagation()
                onEdit()
              }}
              className="min-h-9 text-[11px] font-semibold text-[var(--gold-ink)] hover:underline"
            >
              Editar
            </button>
          )}
        </div>
      </div>
    </div>
  )
}

function WorkRow({
  order,
  onSelect,
  onEdit,
  onChangeStatus,
  onPrint,
}: {
  order: WorkOrder
  onSelect: () => void
  onEdit?: () => void
  onChangeStatus: () => void
  onPrint: () => void
}) {
  // dias até ao prazo, calculados pela BD (vw_trabalho_producao)
  const days = order.diasParaPrazo ?? Number.POSITIVE_INFINITY
  const fechada = ordemFechada(order.estadoOrdem ?? '')
  const isLate = !fechada && days < 0
  const isUrgent = !fechada && !isLate && days <= 2
  const rowBg = isLate
    ? 'bg-red-500/10 hover:bg-red-500/20'
    : isUrgent
      ? 'bg-orange-400/10 hover:bg-orange-400/20'
      : 'bg-[var(--surface)] hover:bg-[var(--soft)]'
  return (
    <div
      onClick={onSelect}
      className={`flex items-center gap-2 px-5 py-3 cursor-pointer transition-colors border-b border-[var(--line)] last:border-b-0 ${rowBg}`}
    >
      <div className="w-[110px] flex-shrink-0">
        <span className="text-[11px] font-mono text-[var(--muted)]">
          {order.ref}
        </span>
      </div>
      <div className="flex-1 min-w-0 grid grid-cols-3 gap-2">
        <div className="min-w-0">
          <p className="text-[12px] text-[var(--ink)] truncate">
            {order.clienteName}
          </p>
          <p className="text-[11px] text-[var(--muted)] truncate">
            {order.medico}
          </p>
        </div>
        <div className="min-w-0">
          <p className="text-[12px] text-[var(--ink)] font-mono truncate">
            {order.identificadorPaciente}
          </p>
          <p className="text-[11px] text-[var(--muted)] truncate font-mono">
            {[order.sexo, order.idade !== null ? `${order.idade}a` : '']
              .filter(Boolean)
              .join(' · ') || '—'}
          </p>
        </div>
        <div className="flex items-center gap-1.5 flex-wrap">
          <NatureBadge natureza={order.natureza} />
          <span className="text-[11px] text-[var(--muted)]">
            {order.tipoName}
          </span>
        </div>
      </div>
      <div className="w-[130px] flex-shrink-0 hidden lg:block">
        <p className="text-[11px] text-[var(--muted)] truncate">
          {order.etapaAtual}
        </p>
      </div>
      <div className="w-[110px] flex-shrink-0 hidden xl:block">
        {order.responsavelName ? (
          <p className="text-[11px] text-[var(--muted)] truncate">
            {order.responsavelName.split(' ')[0]}
          </p>
        ) : (
          <span className="text-[11px] text-[var(--muted)]">—</span>
        )}
      </div>
      <div className="w-20 flex-shrink-0">
        {order.prazo ? (
          <DeadlineBadge prazo={order.prazo} status={order.status} />
        ) : (
          <span className="text-[10px] font-mono text-[var(--muted)]">
            Sem prazo
          </span>
        )}
      </div>
      <div className="w-[130px] flex-shrink-0">
        <EstadoOrdemBadge estado={order.estadoOrdem ?? ''} />
      </div>
      <div className="w-[90px] flex-shrink-0 hidden xl:block">
        <span className="text-[11px] font-mono text-[var(--muted)]">
          {new Date(order.criadoEm).toLocaleDateString('pt-PT', {
            day: '2-digit',
            month: 'short',
          })}
        </span>
      </div>
      <div
        className={`${onEdit ? 'w-44' : 'w-28'} flex-shrink-0 flex items-center`}
      >
        <button
          type="button"
          onClick={(event) => {
            event.stopPropagation()
            onChangeStatus()
          }}
          className="min-h-9 px-2 text-[11px] font-semibold text-[var(--gold-ink)] hover:underline"
        >
          Estado
        </button>
        <button
          type="button"
          onClick={(event) => {
            event.stopPropagation()
            onPrint()
          }}
          className="min-h-9 px-2 text-[11px] font-semibold text-[var(--gold-ink)] hover:underline"
        >
          Imprimir
        </button>
        {onEdit && (
          <button
            type="button"
            onClick={(event) => {
              event.stopPropagation()
              onEdit()
            }}
            className="min-h-9 px-2 text-[11px] font-semibold text-[var(--gold-ink)] hover:underline"
          >
            Editar
          </button>
        )}
      </div>
    </div>
  )
}

// O dia de hoje (no fuso do computador) no formato dos prazos: 2026-12-01
function hojeIso() {
  const hoje = new Date()
  const mes = String(hoje.getMonth() + 1).padStart(2, '0')
  const dia = String(hoje.getDate()).padStart(2, '0')
  return `${hoje.getFullYear()}-${mes}-${dia}`
}

// Grava o "Editar" de um trabalho (só o Administrador), enviando só os campos que mudaram:
//   PATCH /ordens/:id: paciente, médico, prazo, próxima consulta e instruções (são da ordem);
//   PATCH /trabalhos/:id: a cor (é de cada trabalho).
// A BD não apaga datas (um valor vazio fica como estava), por isso as datas podem mudar mas não ficar vazias.
async function guardarEdicao(work: WorkOrder, dados: EditableWorkMetadata) {
  const medico = dados.medico.trim()
  const paciente = dados.identificadorPaciente.trim()
  const cor = dados.cor.trim()
  const instrucoes = dados.descricao.trim()

  if (work.proximaConsulta && !dados.proximaConsulta) {
    throw new Error('A próxima consulta pode mudar, mas não pode ficar vazia.')
  }
  if (dados.prazo && dados.prazo !== work.prazo && dados.prazo < hojeIso()) {
    throw new Error('O prazo de entrega tem de ser de hoje em diante.')
  }
  if (cor.length > 10) {
    throw new Error('A cor tem no máximo 10 caracteres (ex.: A2).')
  }

  const ordem: Record<string, string> = {}
  if (medico !== work.medico) ordem.nome_medico_responsavel = medico
  if (paciente !== work.identificadorPaciente) ordem.nome_paciente = paciente
  if (dados.prazo && dados.prazo !== work.prazo) {
    ordem.prazo_entrega = dados.prazo
  }
  if (dados.proximaConsulta && dados.proximaConsulta !== work.proximaConsulta) {
    ordem.data_proxima_consulta = dados.proximaConsulta
  }
  if (instrucoes !== work.descricao) ordem.observacoes = instrucoes

  if (Object.keys(ordem).length > 0) {
    await pedido('PATCH', `/ordens/${work.ordemId}`, ordem)
  }
  if (cor !== work.cor) {
    await pedido('PATCH', `/trabalhos/${work.id}`, { cor })
  }
}

// Muda o estado da ordem a que o trabalho pertence (a mudança vale para todos os trabalhos da ordem).
//   "Em avaliação": aceitar com prazo (POST /ordens/:id/aceitar) ou rejeitar com motivo;
//   outros estados: só os seguintes que a BD deixa (POST /ordens/:id/estado).
function MudarEstadoModal({
  work,
  onClose,
  onDone,
}: {
  work: WorkOrder
  onClose: () => void
  onDone: () => void
}) {
  const estadoAtual = work.estadoOrdem ?? ''
  const emAvaliacao = estadoAtual === 'Em avaliação'
  const opcoes = emAvaliacao
    ? ['Aceitar', 'Rejeitado']
    : (PROXIMOS_ESTADOS[estadoAtual as EstadoOrdem] ?? [])
  const [escolha, setEscolha] = useState(opcoes[0] ?? '')
  const [prazo, setPrazo] = useState('')
  const [motivo, setMotivo] = useState('')
  const [erro, setErro] = useState('')
  const [aGuardar, setAGuardar] = useState(false)

  const pedeMotivo = ESTADOS_COM_MOTIVO.includes(escolha)

  async function guardar(event: FormEvent) {
    event.preventDefault()
    if (escolha === 'Aceitar' && !prazo) {
      setErro('Indique o prazo de entrega.')
      return
    }
    if (pedeMotivo && !motivo.trim()) {
      setErro('Indique o motivo.')
      return
    }
    setAGuardar(true)
    setErro('')
    try {
      if (escolha === 'Aceitar') {
        await pedido('POST', `/ordens/${work.ordemId}/aceitar`, {
          prazo_entrega: prazo,
        })
      } else {
        await pedido('POST', `/ordens/${work.ordemId}/estado`, {
          estado: escolha,
          ...(pedeMotivo ? { motivo: motivo.trim() } : {}),
        })
      }
      onDone()
    } catch (causa) {
      setErro(
        causa instanceof Error
          ? causa.message
          : 'Não foi possível mudar o estado.',
      )
      setAGuardar(false)
    }
  }

  return (
    <Modal
      title="Estado da ordem"
      subtitle={`${work.ref} · ${work.clienteName} · agora: ${estadoAtual || '—'}`}
      onClose={onClose}
    >
      <form onSubmit={guardar} className="px-6 py-5 space-y-4">
        {opcoes.length === 0 ? (
          <p className="text-[13px] text-[var(--muted)]">
            Esta ordem está "{estadoAtual}" e já não muda de estado.
          </p>
        ) : (
          <>
            <fieldset className="space-y-2">
              <legend className="text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider mb-1">
                {emAvaliacao ? 'Decisão' : 'Passar para'}
              </legend>
              {opcoes.map((opcao) => (
                <label
                  key={opcao}
                  className="flex items-center gap-2 min-h-9 text-[13px] text-[var(--ink)] cursor-pointer"
                >
                  <input
                    type="radio"
                    name="estado"
                    value={opcao}
                    checked={escolha === opcao}
                    onChange={() => {
                      setEscolha(opcao)
                      setErro('')
                    }}
                  />
                  {opcao === 'Aceitar'
                    ? 'Aceitar (fica "Por iniciar")'
                    : opcao === 'Rejeitado'
                      ? 'Rejeitar'
                      : opcao}
                </label>
              ))}
            </fieldset>

            {escolha === 'Aceitar' && (
              <div>
                <Input
                  label="Prazo de entrega"
                  type="date"
                  value={prazo}
                  onChange={setPrazo}
                  required
                />
                <p className="text-[11px] text-[var(--muted)] mt-1">
                  A partir de hoje ({hojeIso().split('-').reverse().join('/')}).
                </p>
              </div>
            )}

            {pedeMotivo && (
              <Textarea
                label={
                  escolha === 'Rejeitado'
                    ? 'Motivo da rejeição'
                    : 'Motivo da espera'
                }
                value={motivo}
                onChange={setMotivo}
                placeholder="A clínica vê este motivo."
              />
            )}
          </>
        )}

        {erro && (
          <p role="alert" className="text-[12px] text-red-700">
            {erro}
          </p>
        )}

        <div className="flex justify-end gap-2 pt-2">
          <Btn variant="ghost" onClick={onClose}>
            Cancelar
          </Btn>
          {opcoes.length > 0 && (
            <Btn
              type="submit"
              variant={escolha === 'Rejeitado' ? 'danger' : 'primary'}
              disabled={aGuardar}
            >
              {aGuardar ? 'A guardar…' : 'Confirmar'}
            </Btn>
          )}
        </div>
      </form>
    </Modal>
  )
}
