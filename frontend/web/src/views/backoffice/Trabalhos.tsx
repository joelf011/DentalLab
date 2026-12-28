import { guardarEdicao } from '../../guardarEdicao'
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
  Modal,
  Input,
  Textarea,
} from '../../components/ui'
import { pedido } from '../../api'
import { AppIcon } from '../../components/icons'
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
  type OrdemApi,
  type TipoTrabalhoApi,
  type TrabalhoApi,
} from '../../conversoes'
import {
  DEADLINE_OPTIONS,
  matchesDeadline,
  semAcentos,
  type DeadlineFilter,
} from '../../workFilters'
import EditWorkModal, {
  type EditableWorkMetadata,
} from '../../components/EditWorkModal'
import ClinicDesktopNewOrder from './ClinicDesktopNewOrder'

const PER_PAGE = 20

// Os cartões do painel abrem as Encomendas com um destes grupos.
// As regras são as da vista vw_resumo_ordens, para os números baterem certo.
export type GrupoPainel =
  | ''
  | 'por_receber'
  | 'em_producao'
  | 'em_espera'
  | 'perto_prazo'
  | 'concluidas'
  | 'a_decorrer'
  | 'atrasadas'

const GRUPOS_PAINEL: Record<
  Exclude<GrupoPainel, ''>,
  { texto: string; regra: (w: WorkOrder) => boolean }
> = {
  por_receber: {
    texto: 'Por receber (Em avaliação)',
    regra: (w) => w.estadoOrdem === 'Em avaliação',
  },
  em_producao: {
    texto: 'Em produção (Por iniciar, Em processamento e Em prova)',
    regra: (w) =>
      ['Por iniciar', 'Em processamento', 'Em prova'].includes(
        w.estadoOrdem ?? '',
      ),
  },
  em_espera: {
    texto: 'Em standby (Em espera)',
    regra: (w) => w.estadoOrdem === 'Em espera',
  },
  perto_prazo: {
    texto: 'Prazo nos próximos 3 dias',
    regra: (w) =>
      !['Concluído', 'Entregue', 'Rejeitado'].includes(w.estadoOrdem ?? '') &&
      w.diasParaPrazo != null &&
      w.diasParaPrazo >= 0 &&
      w.diasParaPrazo <= 3,
  },
  a_decorrer: {
    texto: 'A decorrer (do prazo mais próximo)',
    regra: (w) =>
      ['Por iniciar', 'Em processamento', 'Em prova'].includes(
        w.estadoOrdem ?? '',
      ),
  },
  atrasadas: {
    texto: 'Com prazo excedido',
    regra: (w) =>
      !['Concluído', 'Entregue', 'Rejeitado'].includes(w.estadoOrdem ?? '') &&
      w.diasParaPrazo != null &&
      w.diasParaPrazo < 0,
  },
  concluidas: {
    texto: 'Concluídas e entregues',
    regra: (w) => ['Concluído', 'Entregue'].includes(w.estadoOrdem ?? ''),
  },
}

// Estados das encomendas que o colaborador não vê: ainda não aceites ou rejeitadas
const SO_DO_ADMIN = ['Em avaliação', 'Rejeitado']

interface Props {
  onSelectWork: (id: string) => void
  // O Administrador vê todas as encomendas e pode criar, editar e mudar o estado.
  // O colaborador só vê as aceites e só as pode consultar e imprimir.
  admin?: boolean
  grupoInicial?: GrupoPainel
}

// 'padrao': primeiro as encomendas por aceitar (Em avaliação), depois as mais recentes
type SortKey = 'padrao' | 'prazo' | 'criadoEm' | 'ref' | 'status'
type SortDir = 'asc' | 'desc'

// O aspeto dos cinco filtros das Encomendas (todos iguais)
const FILTRO =
  'px-3 py-1.5 bg-[var(--surface)] border border-[var(--input-line)] rounded-sm text-[12px] text-[var(--ink)] focus:border-[var(--gold-ink)] focus:outline-none cursor-pointer'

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
  { value: '', label: 'Todas as naturezas' },
  { value: 'fisico', label: 'Físico' },
  { value: 'digital', label: 'Digital' },
]

// Uma encomenda (ordem de trabalho) com os seus trabalhos.
// GET /trabalhos devolve um trabalho de cada vez, cada um com os dados da sua ordem.
// Os dados da encomenda (número, clínica, paciente, prazo, estado) são iguais em todos
// os trabalhos dela, por isso lêem-se do primeiro (dados).
interface Encomenda {
  id: string
  dados: WorkOrder
  trabalhos: WorkOrder[]
}

// Junta os trabalhos da mesma ordem numa só encomenda
function agruparPorEncomenda(trabalhos: WorkOrder[]): Encomenda[] {
  const porOrdem = new Map<string, Encomenda>()
  for (const trabalho of trabalhos) {
    const id = trabalho.ordemId ?? trabalho.ref
    const encomenda = porOrdem.get(id)
    if (encomenda) encomenda.trabalhos.push(trabalho)
    else porOrdem.set(id, { id, dados: trabalho, trabalhos: [trabalho] })
  }
  return [...porOrdem.values()]
}

// "3 trabalhos: Coroa, Ponte, Goteira"
function resumoTrabalhos(encomenda: Encomenda) {
  const total = encomenda.trabalhos.length
  const tipos = encomenda.trabalhos.map((w) => w.tipoName).join(', ')
  return `${total} ${total === 1 ? 'trabalho' : 'trabalhos'}: ${tipos}`
}

// Quem está na etapa atual dos trabalhos da encomenda (a coluna "Responsável").
// texto: "—" (sem etapa em curso), "Não atribuído", "Ana" ou "Ana +1";
// nomes: todos os nomes, para o title; atribuido: falso quando não há ninguém.
function responsaveis(encomenda: Encomenda) {
  const estado = encomenda.dados.estadoOrdem ?? ''
  if (['Em avaliação', 'Rejeitado', 'Concluído', 'Entregue'].includes(estado))
    return { texto: '—', nomes: '', atribuido: false }
  // Cada pessoa só conta uma vez, mesmo que tenha vários trabalhos
  const nomes = [
    ...new Set(
      encomenda.trabalhos
        .map((w) => w.responsavelName)
        .filter((nome): nome is string => Boolean(nome) && nome !== '—'),
    ),
  ]
  if (nomes.length === 0)
    return { texto: 'Não atribuído', nomes: '', atribuido: false }
  const primeiro = nomes[0].split(' ')[0]
  const texto =
    nomes.length === 1 ? nomes[0] : `${primeiro} +${nomes.length - 1}`
  return { texto, nomes: nomes.join(', '), atribuido: true }
}

// O texto da coluna "Responsável": a cinzento quando não há nome
function ColunaResponsavel({ encomenda }: { encomenda: Encomenda }) {
  const r = responsaveis(encomenda)
  return (
    <p
      title={r.nomes || r.texto}
      className={`min-w-0 text-[11px] truncate ${
        r.atribuido ? 'text-[var(--ink)]' : 'text-[var(--muted)]'
      }`}
    >
      {r.texto}
    </p>
  )
}

// "Dentes 11, 12 · Cor A2"
function dentesECor(work: WorkOrder) {
  const dentes = [...work.dentes].sort((a, b) => a - b).join(', ')
  return [dentes ? `Dentes ${dentes}` : '', work.cor ? `Cor ${work.cor}` : '']
    .filter(Boolean)
    .join(' · ')
}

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
        <AppIcon
          name={active && dir === 'asc' ? 'chevron-up' : 'chevron-down'}
          className="h-3 w-3"
        />
      </span>
    </button>
  )
}

export default function Trabalhos({
  onSelectWork,
  admin = false,
  grupoInicial = '',
}: Props) {
  const [grupo, setGrupo] = useState<GrupoPainel>(grupoInicial)
  const [trabalhos, setTrabalhos] = useState<WorkOrder[]>([])
  const [tipos, setTipos] = useState<TipoTrabalhoApi[]>([])
  const [loading, setLoading] = useState(true)
  const [erro, setErro] = useState('')
  const [mudarEstado, setMudarEstado] = useState<WorkOrder | null>(null)
  // A ordem a imprimir e os trabalhos dela tal como vêm na lista (com as etapas)
  const [aImprimir, setAImprimir] = useState<{
    ordem: OrdemApi
    trabalhos: WorkOrder[]
  } | null>(null)
  const [search, setSearch] = useState('')
  const [filterStatus, setFilterStatus] = useState('')
  const [filterNat, setFilterNat] = useState<WorkNature | ''>('')
  const [filterCliente, setFilterCliente] = useState('')
  const [filterType, setFilterType] = useState('')
  const [filterDeadline, setFilterDeadline] = useState<DeadlineFilter>('')
  // Vindo de "Trabalhos a decorrer", ordena pelo prazo (o mais urgente primeiro)
  const [sortKey, setSortKey] = useState<SortKey>(
    grupoInicial === 'a_decorrer' ? 'prazo' : 'padrao',
  )
  const [sortDir, setSortDir] = useState<SortDir>('asc')
  const [page, setPage] = useState(1)
  const [showFilters, setShowFilters] = useState(false)
  const [newOrderOpen, setNewOrderOpen] = useState(false)
  const [editingWork, setEditingWork] = useState<WorkOrder | null>(null)
  // as encomendas abertas (com os trabalhos à vista), pelo id da ordem
  const [abertas, setAbertas] = useState<Set<string>>(() => new Set())

  // Abre ou fecha a lista de trabalhos de uma encomenda
  const alternar = (id: string) =>
    setAbertas((atuais) => {
      const novas = new Set(atuais)
      if (novas.has(id)) novas.delete(id)
      else novas.add(id)
      return novas
    })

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

  // Imprimir a encomenda: GET /ordens/:id (a ordem com todos os seus trabalhos).
  // Os trabalhos da lista vão junto, porque são eles que trazem as etapas.
  const imprimir = (encomenda: Encomenda) => {
    pedido<OrdemApi>('GET', `/ordens/${encomenda.dados.ordemId}`)
      .then((ordem) => setAImprimir({ ordem, trabalhos: encomenda.trabalhos }))
      .catch((causa: Error) => window.alert(causa.message))
  }

  // Voltar a pedir a lista (depois de uma mudança de estado, ou ao tentar outra vez)
  const carregar = () => {
    setLoading(true)
    buscarTrabalhos()
  }

  useEffect(() => {
    buscarTrabalhos()
    // a lista de tipos do filtro (se falhar, o filtro fica só com "Todos")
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

  // os trabalhos juntos por encomenda (o colaborador só vê as aceites)
  const encomendas = useMemo(
    () =>
      agruparPorEncomenda(
        admin
          ? trabalhos
          : trabalhos.filter((w) => !SO_DO_ADMIN.includes(w.estadoOrdem ?? '')),
      ),
    [trabalhos, admin],
  )

  // As clínicas do filtro: as que têm encomendas na lista, por ordem alfabética
  const clientes = useMemo(() => {
    const porId = new Map<string, string>()
    for (const e of encomendas)
      porId.set(e.dados.clienteId, e.dados.clienteName)
    return [...porId]
      .map(([id, nome]) => ({ id, nome }))
      .sort((a, b) => a.nome.localeCompare(b.nome, 'pt'))
  }, [encomendas])

  // Os estados do filtro (o colaborador não tem os das encomendas que não vê)
  const opcoesEstado = admin
    ? STATUS_OPTS
    : STATUS_OPTS.filter((o) => !SO_DO_ADMIN.includes(o.value))

  // A pesquisa e o tipo procuram em todos os trabalhos da encomenda;
  // a natureza, o estado, o cliente e o prazo são da própria encomenda.
  // (Cada trabalho traz a natureza da sua encomenda: todos têm a mesma.)
  const filtered = useMemo(() => {
    let data = encomendas
    // Sem acentos nem maiúsculas: "clinica" encontra "Clínica"
    const q = semAcentos(search.trim())
    if (q)
      data = data.filter((e) =>
        e.trabalhos.some((w) =>
          [
            w.ref,
            w.identificadorPaciente,
            w.clienteName,
            w.medico,
            w.tipoName,
            w.etapaAtual,
            w.estadoOrdem ?? '',
            w.natureza === 'digital' ? 'Digital' : 'Físico',
          ].some((campo) => semAcentos(campo).includes(q)),
        ),
      )
    if (grupo) data = data.filter((e) => GRUPOS_PAINEL[grupo].regra(e.dados))
    if (filterStatus)
      data = data.filter((e) => e.dados.estadoOrdem === filterStatus)
    if (filterNat) data = data.filter((e) => e.dados.natureza === filterNat)
    if (filterCliente)
      data = data.filter((e) => e.dados.clienteId === filterCliente)
    if (filterType)
      data = data.filter((e) =>
        e.trabalhos.some((w) => w.tipoName === filterType),
      )
    if (filterDeadline)
      data = data.filter((e) => matchesDeadline(e.dados, filterDeadline))

    data = [...data].sort((encomendaA, encomendaB) => {
      const a = encomendaA.dados
      const b = encomendaB.dados
      let va: string | number = 0,
        vb: string | number = 0
      if (sortKey === 'padrao') {
        const porAceitarA = a.estadoOrdem === 'Em avaliação' ? 0 : 1
        const porAceitarB = b.estadoOrdem === 'Em avaliação' ? 0 : 1
        if (porAceitarA !== porAceitarB) return porAceitarA - porAceitarB
        return new Date(b.criadoEm).getTime() - new Date(a.criadoEm).getTime()
      }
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
    grupo,
    filterStatus,
    filterNat,
    filterCliente,
    filterType,
    filterDeadline,
    sortKey,
    sortDir,
    encomendas,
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
  // Filtros ativos (contando o do painel, se se veio de um cartão)
  const activeFilters = [
    filterStatus,
    filterNat,
    filterCliente,
    filterType,
    filterDeadline,
    grupo,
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
            placeholder="Pesquisar encomendas..."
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
          <AppIcon name="filter" className="h-3.5 w-3.5" />
          Filtros{' '}
          {activeFilters > 0 && (
            <span className="bg-[var(--gold)] text-[var(--primary-foreground)] text-[9px] font-bold w-4 h-4 rounded-full flex items-center justify-center">
              {activeFilters}
            </span>
          )}
        </button>
        {admin && (
          <div className="ml-auto">
            <Btn
              variant="primary"
              size="sm"
              onClick={() => setNewOrderOpen(true)}
            >
              + Nova Encomenda
            </Btn>
          </div>
        )}
      </div>

      {/* Filtros: os cinco com o mesmo aspeto, cada um com o seu aria-label */}
      {showFilters && (
        <div className="flex items-center [&>*]:w-full [&>*]:max-w-full sm:[&>*]:w-auto gap-3 px-4 md:px-7 py-3 border-b border-[var(--line)] bg-[var(--surface)] flex-shrink-0 flex-wrap gap-y-2">
          <select
            aria-label="Filtrar por estado"
            value={filterStatus}
            onChange={(e) => {
              setFilterStatus(e.target.value)
              setPage(1)
            }}
            className={FILTRO}
          >
            {opcoesEstado.map((o) => (
              <option key={o.value} value={o.value}>
                {o.label}
              </option>
            ))}
          </select>
          <select
            aria-label="Filtrar por natureza"
            value={filterNat}
            onChange={(e) => {
              setFilterNat(e.target.value as WorkNature | '')
              setPage(1)
            }}
            className={FILTRO}
          >
            {NAT_OPTS.map((o) => (
              <option key={o.value} value={o.value}>
                {o.label}
              </option>
            ))}
          </select>
          <select
            aria-label="Filtrar por cliente"
            value={filterCliente}
            onChange={(e) => {
              setFilterCliente(e.target.value)
              setPage(1)
            }}
            className={FILTRO}
          >
            <option value="">Todos os clientes</option>
            {clientes.map((c) => (
              <option key={c.id} value={c.id}>
                {c.nome}
              </option>
            ))}
          </select>
          <select
            aria-label="Filtrar por tipo"
            value={filterType}
            onChange={(e) => {
              setFilterType(e.target.value)
              setPage(1)
            }}
            className={FILTRO}
          >
            <option value="">Todos os tipos</option>
            {tipos.map((tipo) => (
              <option key={tipo.id} value={tipo.nome}>
                {tipo.nome}
              </option>
            ))}
          </select>
          <select
            aria-label="Filtrar por prazo"
            value={filterDeadline}
            onChange={(e) => {
              setFilterDeadline(e.target.value as DeadlineFilter)
              setPage(1)
            }}
            className={FILTRO}
          >
            {DEADLINE_OPTIONS.map((o) => (
              <option key={o.value} value={o.value}>
                {o.label}
              </option>
            ))}
          </select>
          {activeFilters > 0 && (
            <button
              onClick={() => {
                setFilterStatus('')
                setFilterNat('')
                setFilterCliente('')
                setFilterType('')
                setFilterDeadline('')
                setGrupo('')
                setPage(1)
              }}
              className="inline-flex items-center gap-1 text-[11px] text-[var(--muted)] hover:text-[var(--badge-standby-text)] transition-colors"
            >
              <AppIcon name="x" className="h-3 w-3" />
              Limpar filtros
            </button>
          )}
          <span className="ml-auto text-[11px] text-[var(--muted)] font-mono">
            {filtered.length} encomenda{filtered.length !== 1 ? 's' : ''}
          </span>
        </div>
      )}

      {grupo && (
        <div className="flex items-center gap-3 px-4 md:px-7 py-2 border-b border-[var(--line)] bg-[var(--gold-soft)] flex-shrink-0">
          <span className="text-[12px] text-[var(--gold-ink)]">
            Do painel: {GRUPOS_PAINEL[grupo].texto}
          </span>
          <button
            onClick={() => {
              setGrupo('')
              setPage(1)
            }}
            className="inline-flex items-center gap-1 text-[11px] text-[var(--muted)] hover:text-[var(--ink)] cursor-pointer"
          >
            <AppIcon name="x" className="h-3 w-3" />
            Ver todas
          </button>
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
              <div className="w-[140px] flex-shrink-0 pl-8">
                <ColHeader
                  label="Nº"
                  sortKey="ref"
                  currentSort={sortKey}
                  dir={sortDir}
                  onSort={handleSort}
                />
              </div>
              <div className="flex-1 min-w-0 grid grid-cols-4 gap-2">
                <span className="min-w-0 truncate text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider">
                  Cliente · Médico
                </span>
                <span className="min-w-0 truncate text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider">
                  Paciente
                </span>
                <span className="min-w-0 truncate text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider">
                  Trabalhos
                </span>
                <span className="min-w-0 truncate text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider">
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
              <div className="w-28 flex-shrink-0 text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider">
                Ações
              </div>
            </div>

            {paged.length === 0 ? (
              <EmptyState
                icon="search"
                title="Sem resultados"
                description="Nenhuma encomenda corresponde aos filtros actuais. Tente ajustar a pesquisa ou filtros."
              />
            ) : (
              <>
                {/* Desktop rows */}
                <div className="hidden lg:block">
                  {paged.map((encomenda) => (
                    <EncomendaRow
                      key={encomenda.id}
                      encomenda={encomenda}
                      aberta={abertas.has(encomenda.id)}
                      onAlternar={() => alternar(encomenda.id)}
                      onSelectWork={onSelectWork}
                      onEditWork={admin ? setEditingWork : undefined}
                      onChangeStatus={
                        admin
                          ? () => setMudarEstado(encomenda.dados)
                          : undefined
                      }
                      onPrint={() => imprimir(encomenda)}
                    />
                  ))}
                </div>
                {/* Mobile cards — shown below md */}
                <div className="lg:hidden">
                  {paged.map((encomenda) => (
                    <EncomendaCard
                      key={encomenda.id}
                      encomenda={encomenda}
                      aberta={abertas.has(encomenda.id)}
                      onAlternar={() => alternar(encomenda.id)}
                      onSelectWork={onSelectWork}
                      onEditWork={admin ? setEditingWork : undefined}
                      onChangeStatus={
                        admin
                          ? () => setMudarEstado(encomenda.dados)
                          : undefined
                      }
                      onPrint={() => imprimir(encomenda)}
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
        <ImprimirOrdem
          ordem={aImprimir.ordem}
          trabalhosComEtapas={aImprimir.trabalhos}
          onFim={() => setAImprimir(null)}
        />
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

interface PropsEncomenda {
  encomenda: Encomenda
  aberta: boolean
  onAlternar: () => void
  onSelectWork: (id: string) => void
  onEditWork?: (work: WorkOrder) => void
  // Só o Administrador muda o estado (sem esta função, o botão não aparece)
  onChangeStatus?: () => void
  onPrint: () => void
}

// Botão da seta: mostra ou esconde os trabalhos da encomenda
function BotaoAbrir({
  aberta,
  referencia,
  onAlternar,
}: {
  aberta: boolean
  referencia: string
  onAlternar: () => void
}) {
  return (
    <button
      type="button"
      aria-expanded={aberta}
      aria-label={`${aberta ? 'Esconder' : 'Ver'} os trabalhos da encomenda ${referencia}`}
      onClick={(event) => {
        event.stopPropagation()
        onAlternar()
      }}
      className="flex h-7 w-7 flex-shrink-0 items-center justify-center rounded-sm text-[var(--muted)] hover:text-[var(--ink)] hover:bg-[var(--soft)]"
    >
      <AppIcon
        name="chevron-right"
        className={`h-4 w-4 transition-transform ${aberta ? 'rotate-90' : ''}`}
      />
    </button>
  )
}

// Botão de texto das ações (Estado, Imprimir, Editar, Abrir)
function BotaoAcao({ texto, onClick }: { texto: string; onClick: () => void }) {
  return (
    <button
      type="button"
      onClick={(event) => {
        event.stopPropagation()
        onClick()
      }}
      className="min-h-9 px-2 text-[11px] font-semibold text-[var(--gold-ink)] hover:underline"
    >
      {texto}
    </button>
  )
}

// Cartão de uma encomenda (ecrãs estreitos). Tocar mostra ou esconde os trabalhos.
function EncomendaCard({
  encomenda,
  aberta,
  onAlternar,
  onSelectWork,
  onEditWork,
  onChangeStatus,
  onPrint,
}: PropsEncomenda) {
  const order = encomenda.dados
  return (
    <div className="border-b border-[var(--line)] last:border-b-0 bg-[var(--surface)]">
      <div
        onClick={onAlternar}
        className="flex gap-2 px-4 py-3.5 cursor-pointer hover:bg-[var(--soft)] transition-colors"
      >
        <BotaoAbrir
          aberta={aberta}
          referencia={order.ref}
          onAlternar={onAlternar}
        />
        <div className="flex-1 min-w-0 space-y-1.5">
          <div className="flex items-center gap-2 flex-wrap">
            <span className="text-[10px] font-mono text-[var(--muted)]">
              {order.ref}
            </span>
            <NatureBadge natureza={order.natureza} />
            <EstadoOrdemBadge estado={order.estadoOrdem ?? ''} />
          </div>
          <p className="text-[13px] text-[var(--ink)] font-mono font-medium truncate">
            {order.identificadorPaciente}
          </p>
          <p className="text-[11px] text-[var(--muted)] truncate">
            {order.clienteName} · {order.medico}
          </p>
          <p className="text-[11px] text-[var(--muted)] truncate">
            {resumoTrabalhos(encomenda)}
          </p>
          <div className="flex items-center gap-1 text-[11px] text-[var(--muted)]">
            <span className="flex-shrink-0">Responsável:</span>
            <ColunaResponsavel encomenda={encomenda} />
          </div>
        </div>
        <div className="flex flex-col items-end justify-between flex-shrink-0">
          {order.prazo ? (
            <DeadlineBadge prazo={order.prazo} status={order.status} />
          ) : (
            <span className="text-[10px] font-mono text-[var(--muted)]">
              Sem prazo
            </span>
          )}
          <div className="flex items-center gap-1 mt-2">
            {onChangeStatus && (
              <BotaoAcao texto="Estado" onClick={onChangeStatus} />
            )}
            <BotaoAcao texto="Imprimir" onClick={onPrint} />
          </div>
        </div>
      </div>
      {aberta && (
        <div className="border-t border-[var(--line)] bg-[var(--soft)]">
          {encomenda.trabalhos.map((work) => (
            <div
              key={work.id}
              onClick={() => onSelectWork(work.id)}
              className="flex items-center gap-3 pl-12 pr-4 py-3 cursor-pointer hover:bg-[var(--surface)] transition-colors border-b border-[var(--line)] last:border-b-0"
            >
              <div className="flex-1 min-w-0 space-y-1">
                <p className="text-[12px] text-[var(--ink)] truncate">
                  {work.tipoName}
                </p>
                <p className="text-[11px] text-[var(--muted)] truncate">
                  {work.etapaAtual || '—'}
                  {work.responsavelName ? ` · ${work.responsavelName}` : ''}
                </p>
              </div>
              {onEditWork && (
                <BotaoAcao texto="Editar" onClick={() => onEditWork(work)} />
              )}
            </div>
          ))}
        </div>
      )}
    </div>
  )
}

// Linha de uma encomenda (ecrãs largos). Carregar mostra ou esconde os trabalhos;
// carregar num trabalho abre o detalhe dele.
function EncomendaRow({
  encomenda,
  aberta,
  onAlternar,
  onSelectWork,
  onEditWork,
  onChangeStatus,
  onPrint,
}: PropsEncomenda) {
  const order = encomenda.dados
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
    <div className="border-b border-[var(--line)] last:border-b-0">
      <div
        onClick={onAlternar}
        className={`flex items-center gap-2 px-5 py-3 cursor-pointer transition-colors ${rowBg}`}
      >
        <div className="w-[140px] flex-shrink-0 flex items-center gap-1">
          <BotaoAbrir
            aberta={aberta}
            referencia={order.ref}
            onAlternar={onAlternar}
          />
          <span className="text-[11px] font-mono text-[var(--muted)]">
            {order.ref}
          </span>
        </div>
        <div className="flex-1 min-w-0 grid grid-cols-4 gap-2">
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
          <div className="min-w-0 flex items-center gap-1.5">
            <NatureBadge natureza={order.natureza} />
            <p className="min-w-0 text-[11px] text-[var(--muted)] truncate">
              {resumoTrabalhos(encomenda)}
            </p>
          </div>
          <div className="min-w-0 flex items-center">
            <ColunaResponsavel encomenda={encomenda} />
          </div>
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
        <div className="w-28 flex-shrink-0 flex items-center">
          {onChangeStatus && (
            <BotaoAcao texto="Estado" onClick={onChangeStatus} />
          )}
          <BotaoAcao texto="Imprimir" onClick={onPrint} />
        </div>
      </div>
      {aberta && (
        <div className="border-t border-[var(--line)] bg-[var(--soft)]">
          {encomenda.trabalhos.map((work) => (
            <TrabalhoRow
              key={work.id}
              work={work}
              onSelect={() => onSelectWork(work.id)}
              onEdit={onEditWork ? () => onEditWork(work) : undefined}
            />
          ))}
        </div>
      )}
    </div>
  )
}

// Um trabalho dentro da encomenda aberta: tipo, dentes e cor, etapa em que está
// (com quantas já estão concluídas) e quem a tem.
function TrabalhoRow({
  work,
  onSelect,
  onEdit,
}: {
  work: WorkOrder
  onSelect: () => void
  onEdit?: () => void
}) {
  const concluidas = work.steps.filter((s) => s.status === 'concluida').length
  return (
    <div
      onClick={onSelect}
      className="flex items-center gap-2 pl-[52px] pr-5 py-2.5 cursor-pointer hover:bg-[var(--surface)] transition-colors border-b border-[var(--line)] last:border-b-0"
    >
      <div className="flex-1 min-w-0 grid grid-cols-4 gap-2 items-center">
        <p className="text-[12px] text-[var(--ink)] truncate">
          {work.tipoName}
        </p>
        <p className="text-[11px] text-[var(--muted)] font-mono truncate">
          {dentesECor(work) || '—'}
        </p>
        <p className="text-[11px] text-[var(--muted)] truncate">
          {work.etapaAtual || '—'}
          {work.steps.length > 0 &&
            ` (${concluidas}/${work.steps.length} etapas)`}
        </p>
        <p className="text-[11px] text-[var(--muted)] truncate">
          {work.responsavelName ?? '—'}
        </p>
      </div>
      <div className="w-28 flex-shrink-0 flex items-center">
        <BotaoAcao texto="Abrir" onClick={onSelect} />
        {onEdit && <BotaoAcao texto="Editar" onClick={onEdit} />}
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
