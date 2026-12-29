import { useEffect, useState } from 'react'
import type { User } from '../../data'
import { NatureBadge, Pagination } from '../../components/ui'
import { pedido } from '../../api'
import { coresDoEstado, estadoClinica, percentagemClinica } from '../../estados'
import {
  formatarDia,
  type ClienteApi,
  type OrdemApi,
  type UtilizadorSessaoApi,
} from '../../conversoes'
import ClinicDesktopNewOrder from './ClinicDesktopNewOrder'
import PedidoAlteracaoClinica from '../../components/PedidoAlteracaoClinica'
import FormularioPalavraPasse from '../../components/FormularioPalavraPasse'
import ClinicDesktopOrderDetail from './ClinicDesktopOrderDetail'
import { AppIcon } from '../../components/icons'

// Encomendas por página na lista
const POR_PAGINA = 20

export type ClinicDesktopView = 'inicio' | 'encomendas' | 'alertas' | 'conta'

interface ClinicDesktopDashboardProps {
  user: User
  activeView: ClinicDesktopView
  onViewChange: (view: ClinicDesktopView) => void
  // Sobe a cada clique no menu (mesmo na secção atual): fecha o detalhe aberto
  toqueMenu: number
}

// Uma notificação de quem está ligado (GET /notificacoes)
interface AlertaApi {
  id: number
  mensagem: string
  data_criacao: string
  lida: boolean
}

// O progresso que a clínica vê: o estado resumido (estados.ts), com a cor da app,
// e a percentagem das etapas já concluídas
function getMacroProgress(order: OrdemApi) {
  const resumo = estadoClinica(order.estado)
  const cores = coresDoEstado(order.estado, true)
  return {
    label: resumo,
    percentage: percentagemClinica(order),
    color: cores.barra,
    textColor: cores.texto,
  }
}

function NeutralDeadline({ deadline }: { deadline: string | null }) {
  return (
    <span className="text-[11px] font-mono text-[#64748B] whitespace-nowrap">
      Prazo: {deadline ? formatarDia(deadline).slice(0, 5) : 'a definir'}
    </span>
  )
}

// Os trabalhos da encomenda num texto curto: "Coroa" ou "Coroa + 1" (como na app)
function resumoTrabalhos(ordem: OrdemApi) {
  if (ordem.trabalhos.length === 0) return 'Sem trabalhos'
  const primeiro = ordem.trabalhos[0].tipo_trabalho
  if (ordem.trabalhos.length === 1) return primeiro
  return `${primeiro} + ${ordem.trabalhos.length - 1}`
}

function OrderCard({
  order,
  onSelect,
}: {
  order: OrdemApi
  onSelect: () => void
}) {
  const progress = getMacroProgress(order)

  return (
    <button
      onClick={onSelect}
      className="w-full text-left bg-[#FFFFFF] border border-[#E5E7EB] rounded-xl p-4 overflow-hidden hover:border-[#C9A227]/40 hover:shadow-sm transition-all"
    >
      <div className="flex items-start justify-between gap-4 mb-2">
        <div className="min-w-0">
          <p className="text-[10px] font-mono text-[#64748B]">
            {order.referencia}
          </p>
          <p className="text-[13px] font-mono font-medium text-[#1F2937] mt-0.5 leading-snug break-words">
            {order.nome_paciente || order.nome_medico_responsavel}
          </p>
        </div>
        <NeutralDeadline deadline={order.prazo_entrega} />
      </div>

      <div className="flex items-center gap-2 flex-wrap">
        <NatureBadge
          natureza={order.natureza === 'DIGITAL' ? 'digital' : 'fisico'}
        />
        <span className="text-[11px] text-[#475569]">
          {resumoTrabalhos(order)}
        </span>
      </div>

      <div className="mt-2.5 pt-2.5 border-t border-[#E5E7EB]">
        <div className="flex items-center justify-between gap-3">
          <span className="text-[10px] text-[#64748B]">
            Progresso da encomenda
          </span>
          <span className={`text-[11px] font-semibold ${progress.textColor}`}>
            {progress.label}
          </span>
        </div>
        <div className="h-1.5 w-full bg-[#E5E7EB] rounded-full overflow-hidden mt-2.5">
          <div
            className={`h-full rounded-full ${progress.color} transition-all duration-500`}
            style={{ width: `${progress.percentage}%` }}
          />
        </div>
      </div>
    </button>
  )
}

// O botão "Nova Encomenda", igual no Início e nas Encomendas
function BotaoNovaEncomenda({ onClick }: { onClick: () => void }) {
  return (
    <button
      onClick={onClick}
      className="inline-flex items-center justify-center self-start gap-2 px-5 py-3 bg-[#C9A227] text-[#1F2937] rounded-md text-[13px] font-semibold hover:bg-[#D4AF37] active:opacity-90 transition-all shadow-sm cursor-pointer"
    >
      <span className="text-[17px] font-medium leading-none">+</span>
      Nova Encomenda
    </button>
  )
}

export default function ClinicDesktopDashboard({
  user,
  activeView,
  onViewChange,
  toqueMenu,
}: ClinicDesktopDashboardProps) {
  const [creatingOrder, setCreatingOrder] = useState(false)
  const [selectedOrderId, setSelectedOrderId] = useState<string | null>(null)
  const [ordens, setOrdens] = useState<OrdemApi[] | null>(null)
  const [clinic, setClinic] = useState<ClienteApi | null>(null)
  const [alertas, setAlertas] = useState<AlertaApi[] | null>(null)
  const [erro, setErro] = useState('')
  const [recarregar, setRecarregar] = useState(0)
  // Página da lista de encomendas (20 de cada vez)
  const [pagina, setPagina] = useState(1)

  // GET /ordens: só as encomendas desta clínica (a API sabe quem é pela sessão),
  // das mais recentes para as mais antigas
  useEffect(() => {
    pedido<OrdemApi[]>('GET', '/ordens')
      .then((lista) => {
        setOrdens(lista)
        setErro('')
      })
      .catch((causa: Error) => setErro(causa.message))
  }, [recarregar])

  // Os dados da clínica (Olá, ... e a Conta): a sessão diz qual é a clínica
  useEffect(() => {
    pedido<UtilizadorSessaoApi>('GET', '/sessao')
      .then((sessao) =>
        sessao.cliente_id === null
          ? null
          : pedido<ClienteApi>('GET', `/clientes/${sessao.cliente_id}`),
      )
      .then((dados) => setClinic(dados ?? null))
      .catch(() => setClinic(null))
  }, [])

  useEffect(() => {
    if (activeView !== 'alertas') return
    pedido<AlertaApi[]>('GET', '/notificacoes')
      .then(setAlertas)
      .catch((causa: Error) => setErro(causa.message))
  }, [activeView])

  const clinicWorks = ordens ?? []
  const recentOrders = clinicWorks.slice(0, 6)
  const starting = clinicWorks.filter(
    (order) => estadoClinica(order.estado) === 'Iniciar',
  ).length
  const processing = clinicWorks.filter(
    (order) => estadoClinica(order.estado) === 'Processamento',
  ).length
  const completed = clinicWorks.filter(
    (order) => estadoClinica(order.estado) === 'Concluído',
  ).length

  // Enquanto as encomendas não chegam (ou se der erro), mostra-se isto no lugar das listas
  const semLista = erro ? (
    <p role="alert" className="text-[13px] text-red-700">
      {erro}
    </p>
  ) : ordens === null ? (
    <p className="text-[13px] text-[#64748B]">A carregar as encomendas…</p>
  ) : clinicWorks.length === 0 ? (
    <p className="text-[13px] text-[#64748B]">Ainda não tem encomendas.</p>
  ) : null

  // Ao mudar de separador (Início, Encomendas...), ou ao clicar outra vez no menu,
  // fecha o detalhe que estava aberto
  const [vistaAnterior, setVistaAnterior] = useState(
    `${activeView}|${toqueMenu}`,
  )
  if (vistaAnterior !== `${activeView}|${toqueMenu}`) {
    setVistaAnterior(`${activeView}|${toqueMenu}`)
    setCreatingOrder(false)
    setSelectedOrderId(null)
    setPagina(1)
  }

  if (selectedOrderId) {
    return (
      <ClinicDesktopOrderDetail
        orderId={selectedOrderId}
        utilizadorId={user.id}
        onBack={() => setSelectedOrderId(null)}
      />
    )
  }

  // O formulário da encomenda nova abre-se no Início ou nas Encomendas
  if (
    creatingOrder &&
    (activeView === 'inicio' || activeView === 'encomendas')
  ) {
    return (
      <ClinicDesktopNewOrder
        onCancel={() => setCreatingOrder(false)}
        onDone={() => {
          setCreatingOrder(false)
          setRecarregar((n) => n + 1)
          onViewChange('encomendas')
        }}
      />
    )
  }

  if (activeView === 'encomendas') {
    return (
      <div className="flex-1 overflow-y-auto">
        <div className="p-4 md:p-7 max-w-[1100px] space-y-5">
          <div className="flex items-start justify-between gap-3 flex-wrap">
            <div>
              <p className="text-[22px] font-serif text-[#1F2937]">
                Encomendas
              </p>
              <p className="text-[12px] text-[#64748B] mt-1">
                Acompanhe o progresso das suas encomendas.
              </p>
            </div>
            <BotaoNovaEncomenda onClick={() => setCreatingOrder(true)} />
          </div>
          <div className="space-y-2.5">
            {semLista}
            {clinicWorks
              .slice((pagina - 1) * POR_PAGINA, pagina * POR_PAGINA)
              .map((order) => (
                <OrderCard
                  key={order.id}
                  order={order}
                  onSelect={() => setSelectedOrderId(String(order.id))}
                />
              ))}
          </div>
          <Pagination
            page={pagina}
            total={clinicWorks.length}
            perPage={POR_PAGINA}
            onChange={setPagina}
          />
        </div>
      </div>
    )
  }

  if (activeView === 'alertas') {
    return (
      <div className="flex-1 overflow-y-auto">
        <div className="p-4 md:p-7 max-w-[1100px] space-y-5">
          <div>
            <p className="text-[22px] font-serif text-[#1F2937]">Alertas</p>
            <p className="text-[12px] text-[#64748B] mt-1">
              Atualizações sobre as suas encomendas.
            </p>
          </div>
          {alertas === null ? (
            <p className="text-[13px] text-[#64748B]">A carregar…</p>
          ) : alertas.length === 0 ? (
            <p className="text-[13px] text-[#64748B]">Não tem alertas.</p>
          ) : (
            alertas.map((alerta) => (
              <div
                key={alerta.id}
                className="bg-[#FFFFFF] border border-[#E5E7EB] rounded-xl p-5"
              >
                <p
                  className={`text-[13px] text-[#1F2937] ${
                    alerta.lida ? '' : 'font-semibold'
                  }`}
                >
                  {alerta.mensagem}
                </p>
                <p className="text-[11px] text-[#64748B] mt-1">
                  {new Date(alerta.data_criacao).toLocaleString('pt-PT', {
                    day: '2-digit',
                    month: '2-digit',
                    hour: '2-digit',
                    minute: '2-digit',
                  })}
                </p>
              </div>
            ))
          )}
        </div>
      </div>
    )
  }

  if (activeView === 'conta') {
    return (
      <div className="flex-1 overflow-y-auto">
        <div className="p-4 md:p-7 max-w-[1100px] space-y-5">
          <div>
            <p className="text-[22px] font-serif text-[#1F2937]">Conta</p>
            <p className="text-[12px] text-[#64748B] mt-1">Dados da clínica.</p>
          </div>
          <div className="bg-[#FFFFFF] border border-[#E5E7EB] rounded-xl overflow-hidden">
            {[
              { label: 'Clínica', value: clinic?.nome },
              { label: 'E-mail', value: clinic?.email },
              { label: 'Telefone', value: clinic?.telefone },
              { label: 'NIF', value: clinic?.nif },
              { label: 'Morada', value: clinic?.morada_faturacao },
            ].map((field, index) => (
              <div
                key={field.label}
                className={`grid grid-cols-1 sm:grid-cols-[110px_1fr] gap-1 sm:gap-4 px-5 py-4 ${
                  index > 0 ? 'border-t border-[#E5E7EB]' : ''
                }`}
              >
                <span className="text-[10px] font-mono text-[#6B7280] uppercase">
                  {field.label}
                </span>
                <span className="text-[13px] text-[#1F2937] break-words min-w-0">
                  {field.value ?? '—'}
                </span>
              </div>
            ))}
          </div>
          {clinic && <PedidoAlteracaoClinica clinica={clinic} />}
          {/* A palavra-passe muda-se logo (não precisa da aprovação do laboratório) */}
          <div className="bg-[#FFFFFF] border border-[#E5E7EB] rounded-xl p-5 space-y-4">
            <div>
              <p className="text-[14px] font-semibold text-[#1F2937]">
                Palavra-passe
              </p>
              <p className="text-[12px] text-[#64748B] mt-1">
                Escreva a palavra-passe atual e a nova. Muda logo, sem precisar
                da aprovação do laboratório.
              </p>
            </div>
            <FormularioPalavraPasse />
          </div>
        </div>
      </div>
    )
  }

  return (
    <div className="flex-1 overflow-y-auto">
      <div className="p-4 md:p-7 max-w-[1100px] space-y-6">
        <div>
          <div>
            <p className="text-[24px] font-serif text-[#1F2937] leading-tight">
              Olá, {clinic?.nome ?? user.name}
            </p>
            <p className="text-[12px] text-[#64748B] mt-1">
              Acompanhe as suas encomendas.
            </p>
          </div>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
          {[
            {
              label: 'Iniciar',
              value: starting,
              color: 'text-slate-700',
              tone: 'neutral',
              background: 'bg-slate-100 border-slate-200',
            },
            {
              label: 'Processamento',
              value: processing,
              color: 'text-amber-800',
              tone: 'info',
              background: 'bg-amber-50 border-amber-100',
            },
            {
              label: 'Concluído',
              value: completed,
              color: 'text-emerald-800',
              tone: 'success',
              background: 'bg-emerald-50 border-emerald-100',
            },
          ].map((summary) => (
            <button
              key={summary.label}
              onClick={() => onViewChange('encomendas')}
              data-tone={summary.value === 0 ? undefined : summary.tone}
              className={`flex flex-col gap-1.5 p-4 rounded-xl border text-left hover:shadow-sm active:opacity-80 transition-all dark-kpi ${summary.background}`}
            >
              <p
                className={`text-[28px] font-serif leading-none dark-kpi-value ${summary.color}`}
              >
                {summary.value}
              </p>
              <p className="text-[11px] text-[#475569]">{summary.label}</p>
            </button>
          ))}
        </div>

        <BotaoNovaEncomenda onClick={() => setCreatingOrder(true)} />

        <div>
          <div className="flex items-center justify-between mb-3">
            <p className="text-[14px] font-semibold text-[#1F2937]">
              Encomendas Recentes
            </p>
            <button
              onClick={() => onViewChange('encomendas')}
              className="inline-flex items-center gap-1 text-[12px] text-[#C9A227] hover:text-[#8A6F14] transition-colors"
            >
              Ver todas
              <AppIcon name="arrow-right" className="h-3.5 w-3.5" />
            </button>
          </div>
          <div className="space-y-2.5">
            {semLista}
            {recentOrders.map((order) => (
              <OrderCard
                key={order.id}
                order={order}
                onSelect={() => setSelectedOrderId(String(order.id))}
              />
            ))}
          </div>
        </div>
      </div>
    </div>
  )
}
