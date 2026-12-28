import { useEffect, useState } from 'react'
import EntityEditor from '../../components/EntityEditor'
import PedidosAlteracao, {
  type AlteracaoApi,
} from '../../components/PedidosAlteracao'
import { ConfirmDialog } from '../../components/ui'
import type { Cliente, WorkOrder } from '../../data'
import { pedido } from '../../api'
import {
  paraCliente,
  paraWorkOrders,
  type ClienteApi,
  type OrdemApi,
  type UtilizadorApi,
} from '../../conversoes'
import { Erro } from '../../formularios'
import {
  ClientStatusBadge,
  StatusBadge,
  DeadlineBadge,
  Avatar,
  Btn,
  SearchInput,
  SectionTitle,
  Field,
  useToast,
} from '../../components/ui'
import { AppIcon } from '../../components/icons'

interface Props {
  onSelectWork: (id: string) => void
}

export default function Clientes({ onSelectWork }: Props) {
  const [clientes, setClientes] = useState<Cliente[]>([])
  const [loading, setLoading] = useState(true)
  const [erro, setErro] = useState('')
  const [versao, setVersao] = useState(0)
  const recarregar = () => setVersao((v) => v + 1)
  const [creating, setCreating] = useState(false)
  const [selected, setSelected] = useState<Cliente | null>(null)
  const [search, setSearch] = useState('')
  const [filterStatus, setFilterStatus] = useState('')
  // Clínicas com pedidos de alteração dos dados por decidir (id da clínica → quantos)
  const [pendentes, setPendentes] = useState<Record<string, number>>({})
  const { ToastEl } = useToast()

  useEffect(() => {
    let atual = true
    pedido<ClienteApi[]>('GET', '/clientes')
      .then((lista) => {
        if (!atual) return
        const convertidos = lista.map(paraCliente)
        setClientes(convertidos)
        setSelected((s) =>
          s ? (convertidos.find((c) => c.id === s.id) ?? s) : null,
        )
        setErro('')
      })
      .catch((causa) => {
        if (atual)
          setErro(
            causa instanceof Error
              ? causa.message
              : 'Não foi possível carregar os clientes.',
          )
      })
      .finally(() => {
        if (atual) setLoading(false)
      })
    return () => {
      atual = false
    }
  }, [versao])

  useEffect(() => {
    let atual = true
    pedido<AlteracaoApi[]>('GET', '/alteracoes-cliente?estado=pendente')
      .then((lista) => {
        if (!atual) return
        const contagem: Record<string, number> = {}
        for (const p of lista)
          contagem[String(p.cliente_id)] =
            (contagem[String(p.cliente_id)] ?? 0) + 1
        setPendentes(contagem)
      })
      .catch(() => {
        // Sem a contagem, a lista mostra-se na mesma
      })
    return () => {
      atual = false
    }
  }, [versao])

  const filtered = clientes.filter((c) => {
    const q = search.toLowerCase()
    const matchQ =
      !q ||
      c.name.toLowerCase().includes(q) ||
      c.email.toLowerCase().includes(q) ||
      c.nif.includes(q)
    const matchS = !filterStatus || c.status === filterStatus
    return matchQ && matchS
  })

  if (selected)
    return (
      <ClienteDetail
        cliente={selected}
        onBack={() => {
          setSelected(null)
          recarregar()
        }}
        onUpdated={(atualizado) => {
          setSelected(atualizado)
          setClientes((prev) =>
            prev.map((item) => (item.id === atualizado.id ? atualizado : item)),
          )
        }}
        onSelectWork={onSelectWork}
      />
    )

  return (
    <div className="flex-1 flex flex-col overflow-hidden">
      {ToastEl}
      {creating && (
        <EntityEditor
          kind="client"
          onClose={() => setCreating(false)}
          onSaved={(client) => {
            setCreating(false)
            setClientes((prev) => [client, ...prev])
            setSelected(client)
            recarregar()
          }}
        />
      )}
      {/* No telemóvel, a pesquisa, o filtro e o botão dobram para a linha seguinte */}
      <div className="flex items-center gap-3 gap-y-2 flex-wrap px-4 md:px-7 py-4 border-b border-[#E5E7EB] flex-shrink-0">
        <div className="flex-1 min-w-48 max-w-xs">
          <SearchInput
            value={search}
            onChange={setSearch}
            placeholder="Nome, NIF ou e-mail..."
          />
        </div>
        <select
          value={filterStatus}
          onChange={(e) => setFilterStatus(e.target.value)}
          className="px-3 py-2 bg-[#FFFFFF] border border-[#E5E7EB] rounded-sm text-[12px] text-[#1F2937] focus:border-[#C9A227]/50 focus:outline-none"
        >
          <option value="">Todos os estados</option>
          <option value="ativo">Ativo</option>
          <option value="suspenso">Suspenso</option>
          <option value="aguarda_validacao">A aguardar validação</option>
        </select>
        <div className="ml-auto">
          <Btn variant="primary" size="sm" onClick={() => setCreating(true)}>
            + Novo Cliente
          </Btn>
        </div>
      </div>

      {erro && (
        <div className="px-7 pt-4 flex-shrink-0">
          <Erro texto={erro} />
        </div>
      )}

      <div className="flex items-center gap-3 px-5 py-2.5 border-b border-[#E5E7EB] bg-[#FFFFFF] flex-shrink-0">
        <span className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider flex-1">
          Clínica / Consultório
        </span>
        <span className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider w-32 hidden lg:block">
          NIF
        </span>
        <span className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider w-24 text-center hidden md:block">
          Trabalhos
        </span>
        <span className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider w-36">
          Estado
        </span>
        <span className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider w-24 text-right hidden xl:block">
          Desde
        </span>
      </div>

      <div className="flex-1 overflow-y-auto bg-white">
        {loading ? (
          <div className="flex items-center justify-center py-16 text-[13px] text-[#64748B]">
            A carregar clientes...
          </div>
        ) : filtered.length === 0 ? (
          <div className="flex items-center justify-center py-16 text-[13px] text-[#64748B]">
            Sem clientes encontrados.
          </div>
        ) : (
          <div>
            {filtered.map((c) => (
              <div
                key={c.id}
                onClick={() => setSelected(c)}
                className="flex items-center gap-3 px-5 py-4 cursor-pointer hover:bg-slate-50 transition-colors border-b border-[#E5E7EB] last:border-b-0"
              >
                <div className="flex items-center gap-3 flex-1 min-w-0">
                  <Avatar name={c.name} size="sm" />
                  <div className="min-w-0">
                    <p className="text-[13px] text-[#1F2937] truncate">
                      {c.name}
                    </p>
                    <p className="text-[11px] text-[#64748B] truncate">
                      {c.email || '—'}
                      {c.phone ? ` · ${c.phone}` : ''}
                    </p>
                  </div>
                </div>
                <div className="w-32 hidden lg:block">
                  <span className="text-[11px] font-mono text-[#64748B]">
                    {c.nif}
                  </span>
                </div>
                <div className="w-24 text-center hidden md:block">
                  <span
                    className={`text-[13px] font-serif ${
                      c.activeWorks > 5 ? 'text-amber-700' : 'text-[#1F2937]'
                    }`}
                  >
                    {c.activeWorks}
                  </span>
                </div>
                <div className="w-36">
                  <ClientStatusBadge status={c.status} />
                  {pendentes[c.id] > 0 && (
                    <p className="mt-1 text-[10px] text-amber-700 dark-warning-text">
                      Alteração por decidir
                    </p>
                  )}
                </div>
                <div className="w-24 text-right hidden xl:block">
                  <span className="text-[11px] font-mono text-[#6B7280]">
                    {c.registeredAt
                      ? new Date(c.registeredAt).toLocaleDateString('pt-PT', {
                          year: 'numeric',
                          month: 'short',
                        })
                      : '—'}
                  </span>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  )
}

function ClienteDetail({
  cliente,
  onBack,
  onUpdated,
  onSelectWork,
}: {
  cliente: Cliente
  onBack: () => void
  onUpdated: (cliente: Cliente) => void
  onSelectWork: (id: string) => void
}) {
  const [editing, setEditing] = useState(false)
  const [action, setAction] = useState<Cliente['status'] | null>(null)
  const [submittingAction, setSubmittingAction] = useState(false)
  const [tab, setTab] = useState('info')
  const [works, setWorks] = useState<WorkOrder[]>([])
  const { show, ToastEl } = useToast()

  useEffect(() => {
    let atual = true
    pedido<OrdemApi[]>('GET', '/ordens')
      .then((ordens) => {
        if (!atual) return
        const convertidos = ordens
          .filter((ordem) => String(ordem.cliente_id) === cliente.id)
          .flatMap(paraWorkOrders)
        setWorks(convertidos)
      })
      .catch(() => {
        if (atual) setWorks([])
      })
    return () => {
      atual = false
    }
  }, [cliente.id])

  const confirmarEstado = async () => {
    if (!action || submittingAction) return
    setSubmittingAction(true)
    try {
      if (action === 'suspenso') {
        await pedido('PATCH', `/clientes/${cliente.id}`, { ativo: false })
      } else if (cliente.status === 'suspenso') {
        await pedido('PATCH', `/clientes/${cliente.id}`, { ativo: true })
      } else {
        const porAprovar = await pedido<UtilizadorApi[]>(
          'GET',
          '/utilizadores?por_aprovar=true',
        )
        for (const conta of porAprovar.filter(
          (u) => String(u.cliente_id) === cliente.id,
        )) {
          await pedido('POST', `/utilizadores/${conta.id}/aprovar`)
        }
      }
      onUpdated(
        paraCliente(await pedido<ClienteApi>('GET', `/clientes/${cliente.id}`)),
      )
      setAction(null)
      show('Estado do cliente atualizado')
    } catch (error) {
      show(
        error instanceof Error
          ? error.message
          : 'Não foi possível atualizar o estado.',
        'error',
      )
    } finally {
      setSubmittingAction(false)
    }
  }

  const tabs = [
    { id: 'info', label: 'Informação' },
    { id: 'trabalhos', label: `Trabalhos (${works.length})` },
    { id: 'alteracoes', label: 'Pedidos de alteração' },
  ]

  return (
    <div className="flex-1 flex flex-col overflow-hidden">
      {ToastEl}
      {editing && (
        <EntityEditor
          kind="client"
          value={cliente}
          onClose={() => setEditing(false)}
          onSaved={(atualizado) => {
            setEditing(false)
            onUpdated(atualizado)
          }}
        />
      )}
      {action && (
        <ConfirmDialog
          title={
            action === 'suspenso'
              ? 'Suspender cliente'
              : cliente.status === 'aguarda_validacao'
                ? 'Aprovar cliente'
                : 'Reativar cliente'
          }
          message={
            action === 'suspenso'
              ? 'O acesso da clínica ficará suspenso. As encomendas e o histórico serão preservados.'
              : 'A clínica ficará ativa e poderá aceder à plataforma.'
          }
          confirmLabel={action === 'suspenso' ? 'Suspender' : 'Confirmar'}
          danger={action === 'suspenso'}
          onCancel={() => setAction(null)}
          onConfirm={() => void confirmarEstado()}
        />
      )}
      <div className="flex items-center gap-3 px-7 py-3 border-b border-[#E5E7EB] flex-shrink-0">
        <button
          onClick={onBack}
          className="text-[#64748B] hover:text-[#1F2937] transition-colors flex items-center gap-1.5 text-[12px]"
        >
          <AppIcon name="arrow-left" className="h-3.5 w-3.5" />
          Clientes
        </button>
        <span className="text-[#9CA3AF]">/</span>
        <span className="text-[12px] text-[#1F2937]">{cliente.name}</span>
        <div className="ml-auto">
          <ClientStatusBadge status={cliente.status} />
        </div>
      </div>

      <div className="px-7 py-5 border-b border-[#E5E7EB] flex items-start gap-4 flex-shrink-0">
        <Avatar name={cliente.name} size="lg" />
        <div className="flex-1">
          <h1 className="text-[22px] font-serif text-[#1F2937]">
            {cliente.name}
          </h1>
          <p className="text-[12px] text-[#64748B] mt-1">
            {cliente.email || '—'}
            {cliente.phone ? ` · ${cliente.phone}` : ''}
          </p>
          <p className="text-[11px] text-[#6B7280] mt-0.5">
            {cliente.address || '—'}
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Btn size="sm" variant="ghost" onClick={() => setEditing(true)}>
            Editar
          </Btn>
          {cliente.status === 'aguarda_validacao' ? (
            <Btn size="sm" variant="primary" onClick={() => setAction('ativo')}>
              Aprovar cliente
            </Btn>
          ) : cliente.status === 'suspenso' ? (
            <Btn size="sm" variant="primary" onClick={() => setAction('ativo')}>
              Reativar
            </Btn>
          ) : (
            <Btn
              size="sm"
              variant="danger"
              onClick={() => setAction('suspenso')}
            >
              Suspender
            </Btn>
          )}
        </div>
      </div>

      <div className="flex items-center border-b border-[#E5E7EB] px-7 flex-shrink-0">
        {tabs.map((t) => (
          <button
            key={t.id}
            onClick={() => setTab(t.id)}
            className={`px-4 py-3 text-[12px] font-medium whitespace-nowrap border-b-2 transition-colors ${
              tab === t.id
                ? 'border-[#C9A227] text-[#C9A227]'
                : 'border-transparent text-[#64748B] hover:text-[#1F2937]'
            }`}
          >
            {t.label}
          </button>
        ))}
      </div>

      <div className="flex-1 overflow-y-auto p-7">
        {tab === 'info' && (
          <div className="max-w-2xl grid grid-cols-2 gap-8">
            <div className="space-y-4">
              <SectionTitle>Dados da Clínica</SectionTitle>
              <Field label="Nome" value={cliente.name} />
              <Field label="NIF" value={cliente.nif} mono />
              <Field label="E-mail" value={cliente.email || '—'} />
              <Field label="Telefone" value={cliente.phone || '—'} />
              <Field label="Morada" value={cliente.address || '—'} />
            </div>
            <div className="space-y-4">
              <SectionTitle>Faturação</SectionTitle>
              <Field label="NIF para faturação" value={cliente.nif} mono />
              <Field
                label="Morada de faturação"
                value={cliente.address || '—'}
              />
              <div className="mt-4 p-3 bg-[#FFFFFF] border border-[#E5E7EB] rounded-sm">
                <p className="text-[11px] text-[#64748B] font-mono">
                  Faturação gerida em sistema externo certificado.
                </p>
              </div>
            </div>
          </div>
        )}

        {tab === 'alteracoes' && (
          <PedidosAlteracao
            clienteId={cliente.id}
            onDecidido={() => {
              pedido<ClienteApi>('GET', `/clientes/${cliente.id}`)
                .then((dados) => onUpdated(paraCliente(dados)))
                .catch(() => {
                  // Os dados novos aparecem ao voltar à lista
                })
            }}
          />
        )}

        {tab === 'trabalhos' && (
          <div className="space-y-1.5 max-w-2xl">
            {works.length === 0 ? (
              <p className="text-[12px] text-[#6B7280]">Sem trabalhos.</p>
            ) : (
              works.map((w) => (
                <div
                  key={w.id}
                  onClick={() => onSelectWork(w.id)}
                  className="flex items-center gap-3 px-4 py-3.5 bg-[#FFFFFF] border border-[#E5E7EB] rounded-sm cursor-pointer hover:border-[#C9A227]/25 transition-colors"
                >
                  <span className="text-[11px] font-mono text-[#64748B] w-[120px] flex-shrink-0">
                    {w.ref}
                  </span>
                  <div className="flex-1 min-w-0">
                    <p className="text-[12px] text-[#1F2937] truncate">
                      {w.descricao || w.tipoName}
                    </p>
                    <p className="text-[11px] text-[#64748B] truncate">
                      {w.medico} · {w.identificadorPaciente || '—'}
                    </p>
                  </div>
                  {w.prazo && (
                    <DeadlineBadge prazo={w.prazo} status={w.status} />
                  )}
                  <StatusBadge status={w.status} stage={w.etapaAtual} />
                </div>
              ))
            )}
          </div>
        )}
      </div>
    </div>
  )
}
