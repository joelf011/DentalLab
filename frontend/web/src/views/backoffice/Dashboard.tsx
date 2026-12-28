import { useEffect, useState } from 'react'
import type { User, WorkOrder } from '../../data'
import { DeadlineBadge, Avatar, WarningBanner } from '../../components/ui'
import { AppIcon, type IconName } from '../../components/icons'
import { pedido } from '../../api'
import EstadoOrdemBadge from '../../components/EstadoOrdemBadge'
import type { GrupoPainel } from './Trabalhos'
import {
  paraWorkOrder,
  type ColaboradorCargaApi,
  type OrdemApi,
  type ResumoOrdensApi,
  type TrabalhoApi,
} from '../../conversoes'
import { estaDisponivel } from '../../workflow'

interface DashboardProps {
  // O colaborador vê o mesmo painel, sem o que é só do Administrador
  // (encomendas por receber, carga da equipa e registo de atividades)
  user: User
  onSelectWork: (id: string) => void
  onNav: (section: string) => void
  // Abre as Encomendas só com as do cartão em que se clicou
  onVerEncomendas: (grupo: GrupoPainel) => void
}

// Uma linha do Registo de Atividades (GET /auditoria), só com o que o painel mostra
interface AtividadeRecenteApi {
  id: number
  data_hora: string
  autor: string | null
  descricao: string
  tipo_acao: string
}

// Ícone e cor de cada tipo de ação na "Actividade Recente"
const ACAO: Record<string, { icon: IconName; color: string }> = {
  Criação: { icon: 'plus', color: 'text-emerald-700 dark-success-text' },
  Estado: { icon: 'circle-half', color: 'text-amber-700 dark-warning-text' },
  Reabertura: { icon: 'refresh', color: 'text-sky-700 dark-info-text' },
  Eliminação: { icon: 'trash', color: 'text-orange-700 dark-error-text' },
}

// Tudo o que o painel mostra, pedido à API ao abrir
// (a equipa e a atividade ficam vazias para o colaborador)
interface DadosPainel {
  resumo: ResumoOrdensApi
  trabalhos: WorkOrder[]
  equipa: ColaboradorCargaApi[]
  emEspera: OrdemApi[]
  atividade: AtividadeRecenteApi[]
}

function KpiCard({
  label,
  value,
  sub,
  tone = 'neutral',
  onClick,
  corEscura,
}: {
  label: string
  value: number
  sub: string
  corEscura?: 'info' | 'warning' | 'success'
  tone?: 'neutral' | 'amber' | 'orange' | 'red' | 'green'
  onClick: () => void
}) {
  const styles = {
    neutral: 'bg-white border-[#E5E7EB]',
    amber: 'bg-amber-50 border-amber-100',
    orange: 'bg-orange-50 border-orange-100',
    red: 'bg-red-50 border-red-100',
    green: 'bg-emerald-50 border-emerald-100',
  }[tone]
  const valueColor =
    tone === 'red'
      ? 'text-red-800'
      : tone === 'orange'
        ? 'text-orange-800'
        : tone === 'amber'
          ? 'text-amber-800'
          : tone === 'green'
            ? 'text-emerald-800'
            : 'text-[#1F2937]'

  return (
    <button
      onClick={onClick}
      title="Ver estas encomendas"
      data-tone={value === 0 ? undefined : corEscura}
      className={`w-full text-left rounded-xl border p-5 space-y-2 shadow-sm hover:shadow-md hover:-translate-y-0.5 transition-all cursor-pointer dark-kpi ${styles}`}
    >
      <p className="text-[10px] font-mono text-[#6B7280] uppercase tracking-widest">
        {label}
      </p>
      <p
        className={`text-[36px] leading-none font-serif font-semibold dark-kpi-value ${valueColor}`}
      >
        {value}
      </p>
      <p className="text-[11px] text-[#64748B] font-mono">{sub}</p>
    </button>
  )
}

function PriorityDeadline({
  prazo,
  dias,
}: {
  prazo: string
  dias?: number | null
}) {
  if (!prazo)
    return (
      <span className="w-14 text-center text-[11px] font-mono text-[#6B7280]">
        —
      </span>
    )
  const isPast = (dias ?? 0) < 0
  return (
    <span
      className={`w-14 text-center text-[11px] font-mono ${
        isPast
          ? 'text-red-700 dark-error-text'
          : dias != null && dias <= 2
            ? 'text-[#475569] dark-warning-text'
            : 'text-[#475569]'
      }`}
    >
      {new Date(prazo).toLocaleDateString('pt-PT', {
        day: '2-digit',
        month: '2-digit',
      })}
    </span>
  )
}

function PriorityRow({
  order,
  onSelect,
}: {
  order: WorkOrder
  onSelect: () => void
}) {
  // dias até ao prazo, calculados pela BD (vw_trabalho_producao)
  const days = order.diasParaPrazo ?? Number.POSITIVE_INFINITY
  const isLate = days < 0
  const isUrgent = !isLate && days <= 2
  const rowBg = isLate
    ? 'bg-red-500/4 hover:bg-red-500/8 dark-error-row'
    : isUrgent
      ? 'bg-orange-400/4 hover:bg-orange-400/8 dark-warning-row'
      : 'hover:bg-slate-50 dark-soft-hover'
  return (
    <>
      {/* Ecrãs pequenos (telemóvel e tablet): um cartão em vez da linha da tabela */}
      <div
        onClick={onSelect}
        className={`lg:hidden flex gap-3 px-4 py-3 cursor-pointer transition-colors border-b border-[#E5E7EB] last:border-b-0 ${rowBg}`}
      >
        <div className="flex-1 min-w-0 space-y-1">
          <div className="flex items-center gap-2 flex-wrap">
            <span className="text-[10px] font-mono text-[#64748B]">
              {order.ref}
            </span>
            <EstadoOrdemBadge estado={order.estadoOrdem ?? ''} />
          </div>
          <p className="text-[12px] text-[#1F2937] truncate">
            {order.tipoName}
            {order.descricao ? ` — ${order.descricao}` : ''}
          </p>
          <p className="text-[11px] text-[#64748B] truncate">
            {order.clienteName}
            {order.identificadorPaciente
              ? ` · ${order.identificadorPaciente}`
              : ''}
          </p>
          <p className="text-[11px] text-[#475569] truncate">
            {order.etapaAtual || '—'}
            {` · ${order.responsavelName || 'Não atribuído'}`}
          </p>
        </div>
        <div className="flex-shrink-0 pt-0.5">
          <PriorityDeadline prazo={order.prazo} dias={order.diasParaPrazo} />
        </div>
      </div>

      <div
        onClick={onSelect}
        className={`hidden lg:grid grid-cols-[110px_minmax(180px,1fr)_96px_112px_64px_132px] items-center gap-3 px-5 py-3 min-w-[760px] cursor-pointer transition-colors border-b border-[#E5E7EB] last:border-b-0 ${rowBg}`}
      >
        <span className="text-[11px] font-mono text-[#64748B]">
          {order.ref}
        </span>
        <div className="flex-1 min-w-0">
          <p className="text-[12px] text-[#1F2937] truncate">
            {order.tipoName}
            {order.descricao ? ` — ${order.descricao}` : ''}
          </p>
          <p className="text-[11px] text-[#64748B] truncate">
            {order.clienteName} · {order.identificadorPaciente}
          </p>
        </div>
        <span className="text-[11px] text-[#475569] truncate">
          {order.etapaAtual}
        </span>
        <div className="flex items-center gap-1.5 min-w-0">
          {order.responsavelName && order.responsavelName !== '—' ? (
            <>
              <Avatar name={order.responsavelName} size="xs" />
              <span className="text-[11px] text-[#64748B] truncate">
                {order.responsavelName.split(' ')[0]}
              </span>
            </>
          ) : (
            <span className="text-[11px] text-[#6B7280]">Não atribuído</span>
          )}
        </div>
        <div className="flex justify-center">
          <PriorityDeadline prazo={order.prazo} dias={order.diasParaPrazo} />
        </div>
        <div className="flex justify-start">
          <EstadoOrdemBadge estado={order.estadoOrdem ?? ''} />
        </div>
      </div>
    </>
  )
}

function StaffLoad({
  equipa,
  onOpenTeam,
}: {
  equipa: ColaboradorCargaApi[]
  onOpenTeam: () => void
}) {
  return (
    <section className="overflow-hidden rounded-xl border border-[var(--line)] bg-[var(--surface)] shadow-sm">
      <div className="flex items-center justify-between border-b border-[var(--line)] px-5 py-4">
        <div>
          <h2 className="text-[13px] font-semibold text-[var(--ink)]">
            Carga por Colaborador
          </h2>
          <p className="mt-0.5 text-[10px] text-[var(--muted)]">
            Capacidade e distribuição atual da equipa
          </p>
        </div>
        <button
          onClick={onOpenTeam}
          className="inline-flex items-center gap-1 text-[11px] text-[var(--muted)] hover:text-[var(--gold-ink)] transition-colors"
        >
          Ver equipa
          <AppIcon name="arrow-right" className="h-3 w-3" />
        </button>
      </div>
      <div className="grid grid-cols-2 divide-x divide-[var(--soft)] lg:grid-cols-3 xl:grid-cols-5">
        {equipa.length === 0 && (
          <p className="p-4 text-[11px] text-[var(--muted)]">
            Sem colaboradores ativos
          </p>
        )}
        {equipa.map((c) => {
          const ativos = c.trabalhos_por_acabar ?? 0
          return (
            <div key={c.id} className="flex flex-col gap-2 p-4">
              <div className="flex items-center gap-2">
                <Avatar name={c.nome} size="xs" />
                <div className="min-w-0">
                  <p className="truncate text-[11px] text-[var(--ink)]">
                    {c.nome}
                  </p>
                  <div className="flex items-center gap-1">
                    <span
                      className={`h-1.5 w-1.5 flex-shrink-0 rounded-full ${
                        c.disponibilidade === 'Ausente'
                          ? 'bg-zinc-500'
                          : c.disponibilidade === 'Ocupado'
                            ? 'bg-amber-500 dark-warning-dot'
                            : 'bg-emerald-500 dark-success-dot'
                      }`}
                    />
                    <span className="truncate text-[9px] text-[var(--muted)]">
                      {c.cargo}
                      {c.disponibilidade ? ` · ${c.disponibilidade}` : ''}
                    </span>
                  </div>
                </div>
              </div>
              <div className="mt-1 flex items-center justify-between">
                <span className="text-[10px] text-[var(--muted)]">Ativos</span>
                <span
                  className={`text-[18px] font-serif ${
                    ativos > 2
                      ? 'text-amber-700 dark-warning-text'
                      : 'text-[var(--ink)]'
                  }`}
                >
                  {ativos}
                </span>
              </div>
              <div className="h-1 overflow-hidden rounded-full bg-[var(--line)]">
                <div
                  className={`h-full rounded-full ${
                    ativos >= 3
                      ? 'bg-amber-500 dark-warning-dot'
                      : 'bg-[var(--gold)]'
                  }`}
                  style={{ width: `${Math.min(100, ativos * 33)}%` }}
                />
              </div>
            </div>
          )
        })}
      </div>
    </section>
  )
}

// As etapas que se podem assumir (painel do colaborador). Carregar abre o trabalho.
function Disponiveis({
  trabalhos,
  onSelectWork,
  onVerTodos,
}: {
  trabalhos: WorkOrder[]
  onSelectWork: (id: string) => void
  onVerTodos: () => void
}) {
  return (
    <div className="bg-white rounded-md shadow-sm overflow-hidden">
      <div className="flex items-center justify-between px-5 py-4 border-b border-[#E5E7EB]">
        <h2 className="text-[13px] font-semibold text-[#1F2937] flex items-center gap-2">
          Disponíveis para assumir
          <span className="text-[10px] font-mono font-medium px-2 py-0.5 bg-sky-50 text-sky-800 rounded-md">
            {trabalhos.length}
          </span>
        </h2>
        {trabalhos.length > 0 && (
          <button
            onClick={onVerTodos}
            className="inline-flex items-center gap-1 text-[11px] text-[#64748B] hover:text-[#C9A227] transition-colors"
          >
            Ver todos
            <AppIcon name="arrow-right" className="h-3 w-3" />
          </button>
        )}
      </div>
      {trabalhos.length === 0 ? (
        <p className="px-5 py-4 text-[12px] text-[#9CA3AF]">
          Nenhuma etapa por assumir
        </p>
      ) : (
        trabalhos.slice(0, 5).map((w) => (
          <div
            key={w.id}
            onClick={() => onSelectWork(w.id)}
            title="Abrir o trabalho"
            className="px-5 py-3.5 border-b border-[#E5E7EB] last:border-b-0 cursor-pointer hover:bg-slate-50 transition-colors"
          >
            <div className="flex items-center justify-between gap-2">
              <span className="text-[11px] font-mono text-[#64748B]">
                {w.ref}
              </span>
              {w.prazo && <DeadlineBadge prazo={w.prazo} status={w.status} />}
            </div>
            <p className="text-[12px] text-[#1F2937] mt-1 truncate">
              {w.tipoName} · {w.clienteName}
            </p>
            <p className="text-[11px] text-[#64748B] mt-0.5 truncate">
              Etapa: {w.etapaAtual || '—'}
            </p>
          </div>
        ))
      )}
    </div>
  )
}

export default function Dashboard({
  user,
  onSelectWork,
  onNav,
  onVerEncomendas,
}: DashboardProps) {
  const [dados, setDados] = useState<DadosPainel | null>(null)
  const [erro, setErro] = useState('')
  const admin = user.role === 'admin'

  useEffect(() => {
    Promise.all([
      pedido<ResumoOrdensApi>('GET', '/ordens/resumo'),
      pedido<TrabalhoApi[]>('GET', '/trabalhos?abertos=true'),
      // a carga da equipa e o registo de atividades são só do Administrador
      admin
        ? pedido<ColaboradorCargaApi[]>('GET', '/colaboradores')
        : Promise.resolve([]),
      pedido<OrdemApi[]>(
        'GET',
        `/ordens?estado=${encodeURIComponent('Em espera')}`,
      ),
      admin
        ? pedido<{ itens: AtividadeRecenteApi[] }>(
            'GET',
            '/auditoria?pagina=1&tamanho=5',
          )
        : Promise.resolve({ itens: [] }),
    ])
      .then(([resumo, trabalhos, equipa, emEspera, atividade]) =>
        setDados({
          resumo,
          trabalhos: trabalhos.map(paraWorkOrder),
          equipa: equipa.filter((pessoa) => pessoa.cargo !== 'Administrador'),
          emEspera,
          atividade: atividade.itens,
        }),
      )
      .catch((causa: Error) => setErro(causa.message))
  }, [admin])

  if (erro)
    return (
      <div className="flex-1 flex items-center justify-center p-7">
        <p role="alert" className="text-[13px] text-red-700 dark-error-text">
          {erro}
        </p>
      </div>
    )

  if (!dados)
    return (
      <div className="flex-1 flex items-center justify-center p-7">
        <p className="text-[13px] text-[#64748B]">A carregar o painel…</p>
      </div>
    )

  const { resumo } = dados
  // A decorrer: os trabalhos das encomendas "Por iniciar", "Em processamento" e "Em prova",
  // do prazo mais próximo (os atrasados primeiro) para o mais distante. A API já os devolve
  // por prazo. Os "Em espera" ficam de fora (têm a secção Em Standby). Mostram-se os 8 primeiros.
  const aDecorrer = dados.trabalhos.filter((w) =>
    ['Por iniciar', 'Em processamento', 'Em prova'].includes(
      w.estadoOrdem ?? '',
    ),
  )
  const urgentes = aDecorrer.slice(0, 8)
  const disponiveis = dados.trabalhos.filter(estaDisponivel)

  return (
    <div className="flex-1 overflow-y-auto">
      <div className="p-4 md:p-7 space-y-6 max-w-[1600px]">
        {/* KPIs */}
        <div
          className={`grid grid-cols-2 gap-3 ${admin ? 'lg:grid-cols-5' : 'lg:grid-cols-4'}`}
        >
          {admin && (
            <KpiCard
              label="Por Receber"
              value={resumo.por_receber}
              sub="aguardam aceitação"
              onClick={() => onVerEncomendas('por_receber')}
            />
          )}
          <KpiCard
            label="Em Produção"
            corEscura="info"
            value={resumo.em_producao}
            sub="trabalhos activos"
            tone="amber"
            onClick={() => onVerEncomendas('em_producao')}
          />
          <KpiCard
            label="Em Standby"
            corEscura="warning"
            value={resumo.em_espera}
            sub="aguardam retoma"
            tone="orange"
            onClick={() => onVerEncomendas('em_espera')}
          />
          <KpiCard
            label="Próx. do Prazo"
            corEscura="warning"
            value={resumo.perto_prazo}
            sub="nos próximos 3 dias"
            tone={resumo.perto_prazo > 2 ? 'red' : 'neutral'}
            onClick={() => onVerEncomendas('perto_prazo')}
          />
          <KpiCard
            label="Concluídos (mês)"
            corEscura="success"
            value={resumo.concluidas_mes}
            sub={new Date().toLocaleDateString('pt-PT', {
              month: 'long',
              year: 'numeric',
              timeZone: 'Europe/Lisbon',
            })}
            tone="green"
            onClick={() => onVerEncomendas('concluidas')}
          />
        </div>

        {resumo.atrasadas > 0 && (
          <WarningBanner
            tone="error"
            message={`${resumo.atrasadas} orde${
              resumo.atrasadas > 1 ? 'ns' : 'm'
            } com prazo excedido — requer atenção imediata.`}
            acao={{
              texto: 'Ver encomendas',
              onClick: () => onVerEncomendas('atrasadas'),
            }}
          />
        )}

        {admin && (
          <StaffLoad
            equipa={dados.equipa}
            onOpenTeam={() => onNav('colaboradores')}
          />
        )}

        {/* Main grid */}
        <div className="grid grid-cols-1 xl:grid-cols-3 gap-5">
          {/* Trabalhos a decorrer */}
          <div className="xl:col-span-2 bg-white rounded-md shadow-sm overflow-hidden dark-panel flex flex-col">
            <div className="flex items-center justify-between gap-3 flex-wrap px-5 py-4 border-b border-[#E5E7EB]">
              <div className="flex items-center gap-2 flex-wrap">
                <h2 className="text-[13px] font-semibold text-[#1F2937]">
                  Trabalhos a decorrer
                </h2>
                <span className="text-[10px] font-mono font-medium px-2 py-1 bg-orange-50 text-orange-800 rounded-md dark-neutral-badge">
                  {aDecorrer.length} trabalho{aDecorrer.length !== 1 ? 's' : ''}
                </span>
              </div>
              <button
                onClick={() => onVerEncomendas('a_decorrer')}
                className="inline-flex items-center gap-1 text-[11px] text-[#64748B] hover:text-[#C9A227] transition-colors"
              >
                Ver todos
                <AppIcon name="arrow-right" className="h-3 w-3" />
              </button>
            </div>

            {/* a tabela desliza dentro do cartão quando não cabe; nada sai do ecrã */}
            <div className="overflow-x-auto">
              {/* Sub-header (só em ecrãs grandes; nos pequenos cada linha é um cartão) */}
              <div className="hidden lg:grid grid-cols-[110px_minmax(180px,1fr)_96px_112px_64px_132px] items-center gap-3 px-5 py-2 min-w-[760px] bg-[#FFFFFF] border-b border-[#E5E7EB]">
                <span className="text-[9px] font-mono text-[#9CA3AF] uppercase tracking-widest">
                  Referência
                </span>
                <span className="text-[9px] font-mono text-[#9CA3AF] uppercase tracking-widest">
                  Trabalho · Cliente
                </span>
                <span className="text-[9px] font-mono text-[#9CA3AF] uppercase tracking-widest">
                  Etapa
                </span>
                <span className="text-[9px] font-mono text-[#9CA3AF] uppercase tracking-widest">
                  Responsável
                </span>
                <span className="text-[9px] font-mono text-[#9CA3AF] uppercase tracking-widest text-center">
                  Prazo
                </span>
                <span className="text-[9px] font-mono text-[#9CA3AF] uppercase tracking-widest">
                  Estado
                </span>
              </div>

              <div>
                {urgentes.length === 0 ? (
                  <div className="flex items-center justify-center py-12 text-[#9CA3AF] text-[12px]">
                    Sem trabalhos a decorrer
                  </div>
                ) : (
                  urgentes.map((o) => (
                    <PriorityRow
                      key={o.id}
                      order={o}
                      onSelect={() => onSelectWork(o.id)}
                    />
                  ))
                )}
              </div>
            </div>
          </div>

          {/* Right column */}
          <div className="space-y-4">
            {!admin && (
              <Disponiveis
                trabalhos={disponiveis}
                onSelectWork={onSelectWork}
                onVerTodos={() => onNav('disponiveis')}
              />
            )}

            {/* Activity feed */}
            {admin && (
              <div className="bg-white rounded-md shadow-sm overflow-hidden dark-panel">
                <div className="px-5 py-4 border-b border-[#E5E7EB]">
                  <h2 className="text-[13px] font-semibold text-[#1F2937]">
                    Actividade Recente
                  </h2>
                </div>
                <div className="divide-y divide-[#E5E7EB] dark-divide">
                  {dados.atividade.length === 0 && (
                    <p className="px-4 py-3 text-[12px] text-[#9CA3AF]">
                      Sem atividade registada
                    </p>
                  )}
                  {dados.atividade.map((e) => {
                    const acao = ACAO[e.tipo_acao] ?? {
                      icon: 'check',
                      color: 'text-emerald-700 dark-success-text',
                    }
                    return (
                      <div
                        key={e.id}
                        className="flex items-start gap-3 px-4 py-3"
                      >
                        <AppIcon
                          name={acao.icon}
                          className={`h-3.5 w-3.5 mt-0.5 ${acao.color}`}
                        />
                        <div className="flex-1 min-w-0">
                          <p className="text-[11px] text-[#1F2937] leading-snug">
                            {e.autor ? `${e.autor}: ` : ''}
                            {e.descricao}
                          </p>
                          <p className="text-[10px] text-[#6B7280] font-mono mt-0.5">
                            {new Date(e.data_hora).toLocaleString('pt-PT', {
                              day: '2-digit',
                              month: '2-digit',
                              hour: '2-digit',
                              minute: '2-digit',
                            })}
                          </p>
                        </div>
                      </div>
                    )
                  })}
                </div>
              </div>
            )}

            {/* Standby */}
            <div className="bg-white rounded-md shadow-sm overflow-hidden dark-panel">
              <div className="flex items-center justify-between px-5 py-4 border-b border-[#E5E7EB]">
                <h2 className="text-[13px] font-semibold text-orange-700 dark-warning-text flex items-center gap-2">
                  <span className="w-1.5 h-1.5 rounded-full bg-orange-400 dark-warning-dot" />
                  Em Standby
                </h2>
                <span className="text-[10px] font-mono text-orange-700 dark-warning-text">
                  {dados.emEspera.length}
                </span>
              </div>
              {dados.emEspera.length === 0 ? (
                <p className="px-5 py-4 text-[12px] text-[#9CA3AF]">
                  Nenhum trabalho em standby
                </p>
              ) : (
                dados.emEspera.map((o) => (
                  <div
                    key={o.id}
                    onClick={() => onVerEncomendas('em_espera')}
                    title="Ver as encomendas em espera"
                    className="px-5 py-3.5 border-b border-[#E5E7EB] last:border-b-0 cursor-pointer hover:bg-slate-50 dark-soft-hover transition-colors"
                  >
                    <div className="flex items-center justify-between">
                      <span className="text-[11px] font-mono text-[#64748B]">
                        {o.referencia}
                      </span>
                      {o.prazo_entrega && (
                        <DeadlineBadge
                          prazo={o.prazo_entrega}
                          status="em_standby"
                        />
                      )}
                    </div>
                    <p className="text-[12px] text-[#1F2937] mt-1 truncate">
                      {o.cliente} ·{' '}
                      {o.trabalhos.map((t) => t.tipo_trabalho).join(', ')}
                    </p>
                    {o.motivo_espera && (
                      <p className="text-[11px] text-[#64748B] mt-0.5 truncate italic">
                        "{o.motivo_espera}"
                      </p>
                    )}
                  </div>
                ))
              )}
            </div>
          </div>
        </div>
      </div>
    </div>
  )
}
