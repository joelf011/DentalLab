import { useEffect, useState } from 'react'
import type { WorkNature, WorkOrder } from '../../data'
import { pedido } from '../../api'
import {
  paraWorkOrder,
  type TipoTrabalhoApi,
  type TrabalhoApi,
} from '../../conversoes'
import {
  Btn,
  ConfirmDialog,
  ErrorState,
  Select,
  useToast,
} from '../../components/ui'
import { CartaoTrabalho, Selo } from '../../components/CartaoTrabalho'
import { AppIcon } from '../../components/icons'
import { estaDisponivel, etapaAtual } from '../../workflow'
import {
  DEADLINE_OPTIONS,
  matchesDeadline,
  type DeadlineFilter,
} from '../../workFilters'

// "Disponíveis" do colaborador: os trabalhos em produção cuja etapa atual ainda
// ninguém assumiu (a mesma regra da aba Disponíveis da app).
// Carregar no cartão abre o trabalho; "Assumir Etapa" assume-a logo (depois de confirmar):
// fica do colaborador e começa (POST /etapas-trabalho/:id/assumir).

interface Props {
  onSelectWork: (id: string) => void
}

export default function Disponiveis({ onSelectWork }: Props) {
  const [trabalhos, setTrabalhos] = useState<WorkOrder[]>([])
  const [tipos, setTipos] = useState<string[]>([])
  const [aCarregar, setACarregar] = useState(true)
  const [erro, setErro] = useState('')
  const [versao, setVersao] = useState(0)
  const [filtroTipo, setFiltroTipo] = useState('')
  const [filtroNatureza, setFiltroNatureza] = useState<WorkNature | ''>('')
  const [filtroPrazo, setFiltroPrazo] = useState<DeadlineFilter>('')
  // O trabalho cuja etapa se vai assumir (abre a janela de confirmação)
  const [aAssumir, setAAssumir] = useState<WorkOrder | null>(null)
  const [aEnviar, setAEnviar] = useState(false)
  const { show, ToastEl } = useToast()
  const recarregar = () => setVersao((v) => v + 1)

  // GET /trabalhos?abertos=true e os tipos de trabalho (para o filtro)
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
  }, [versao])

  // Assumir a etapa atual: fica de quem a assume e começa logo
  const assumir = async () => {
    const etapa = aAssumir && etapaAtual(aAssumir)
    if (!etapa || aEnviar) return
    setAEnviar(true)
    try {
      await pedido('POST', `/etapas-trabalho/${etapa.id}/assumir`)
      show(`Etapa "${etapa.name}" assumida: está em Os Meus Trabalhos`)
      recarregar()
    } catch (causa) {
      // Ex.: outra pessoa assumiu-a entretanto (a lista volta a ser pedida)
      show(
        causa instanceof Error
          ? causa.message
          : 'Não foi possível assumir a etapa.',
        'error',
      )
      recarregar()
    } finally {
      setAEnviar(false)
      setAAssumir(null)
    }
  }

  // Os disponíveis, com os filtros, do prazo mais próximo para o mais distante
  const disponiveis = trabalhos
    .filter(estaDisponivel)
    .filter(
      (w) =>
        (!filtroTipo || w.tipoName === filtroTipo) &&
        (!filtroNatureza || w.natureza === filtroNatureza) &&
        matchesDeadline(w, filtroPrazo),
    )
    .sort(
      (a, b) =>
        (a.prazo ? new Date(a.prazo).getTime() : Infinity) -
        (b.prazo ? new Date(b.prazo).getTime() : Infinity),
    )
  const comFiltros = Boolean(filtroTipo || filtroNatureza || filtroPrazo)

  return (
    <div className="flex-1 overflow-y-auto">
      {ToastEl}
      {aAssumir && (
        <ConfirmDialog
          title="Assumir etapa"
          message={`Vai ficar com a etapa "${etapaAtual(aAssumir)?.name ?? '—'}" de ${aAssumir.ref} (${aAssumir.tipoName}), e ela começa já.`}
          confirmLabel={aEnviar ? 'A assumir…' : 'Assumir'}
          onConfirm={assumir}
          onCancel={() => setAAssumir(null)}
        />
      )}
      <div className="p-4 md:p-7 max-w-[1500px] space-y-4">
        {/* Filtros */}
        <div className="flex flex-wrap items-end gap-3 rounded-xl border border-[var(--line)] bg-[var(--surface)] p-4">
          <div className="min-w-48 flex-1">
            <Select
              label="Tipo de trabalho"
              value={filtroTipo}
              onChange={setFiltroTipo}
              options={[
                { value: '', label: 'Todos os tipos' },
                ...tipos.map((tipo) => ({ value: tipo, label: tipo })),
              ]}
            />
          </div>
          <div className="min-w-40 flex-1">
            <Select
              label="Natureza"
              value={filtroNatureza}
              onChange={(valor) => setFiltroNatureza(valor as WorkNature | '')}
              options={[
                { value: '', label: 'Todas' },
                { value: 'fisico', label: 'Físico' },
                { value: 'digital', label: 'Digital' },
              ]}
            />
          </div>
          <div className="min-w-40 flex-1">
            <Select
              label="Prazo"
              value={filtroPrazo}
              onChange={(valor) => setFiltroPrazo(valor as DeadlineFilter)}
              options={[...DEADLINE_OPTIONS]}
            />
          </div>
          {comFiltros && (
            <Btn
              variant="ghost"
              onClick={() => {
                setFiltroTipo('')
                setFiltroNatureza('')
                setFiltroPrazo('')
              }}
            >
              <AppIcon name="x" className="h-3 w-3" />
              Limpar filtros
            </Btn>
          )}
          <span className="pb-2 ml-auto text-[11px] font-mono text-[var(--muted)]">
            {disponiveis.length} disponíve
            {disponiveis.length === 1 ? 'l' : 'is'}
          </span>
        </div>

        {aCarregar ? (
          <p role="status" className="text-[13px] text-[var(--muted)]">
            A carregar os trabalhos…
          </p>
        ) : erro ? (
          <ErrorState message={erro} onRetry={recarregar} />
        ) : disponiveis.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-16 text-center bg-[var(--surface)] border border-[var(--line)] rounded-xl">
            <AppIcon name="inbox" className="h-8 w-8 text-[#D1D5DB] mb-3" />
            <p className="text-[13px] text-[var(--muted)] font-serif">
              {comFiltros
                ? 'Nenhuma etapa disponível com estes filtros'
                : 'Não há etapas por assumir'}
            </p>
          </div>
        ) : (
          <div className="space-y-2.5">
            {disponiveis.map((work) => (
              <CartaoTrabalho
                key={work.id}
                work={work}
                onSelect={() => onSelectWork(work.id)}
                selo={
                  <Selo
                    texto="Por assumir"
                    fundo="bg-sky-50 text-sky-800"
                    ponto="bg-sky-500"
                  />
                }
              >
                <Btn variant="primary" onClick={() => setAAssumir(work)}>
                  <AppIcon name="user" className="h-3.5 w-3.5" />
                  Assumir Etapa
                </Btn>
              </CartaoTrabalho>
            ))}
          </div>
        )}
      </div>
    </div>
  )
}
