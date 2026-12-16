import { useEffect, useRef, useState } from 'react'
import type { User, WorkOrder } from '../../data'
import { pedido } from '../../api'
import { paraWorkOrder, type TrabalhoApi } from '../../conversoes'
import {
  DeadlineBadge,
  ErrorState,
  NatureBadge,
  StatusBadge,
  useToast,
} from '../../components/ui'
import StepCompletion from '../../components/StepCompletion'
import { AppIcon } from '../../components/icons'
import type { StepTransition } from '../../workflow'
import { eMeu, emProducao, estadoAoRetomar, etapaAtual } from '../../workflow'

// "Os Meus Trabalhos" do colaborador: os trabalhos cuja etapa atual é dele
// (assumida por ele ou atribuída a ele). As mesmas regras da app:
// - em curso: Standby ou Concluir Etapa;
// - atribuída mas por começar: Iniciar Etapa;
// - em espera: Retomar.

interface Props {
  user: User
  onSelectWork: (id: string) => void
}

// Referência, estado, descrição, natureza, clínica e etapa (igual em todos os cartões)
function Cabecalho({
  work,
  selo,
  corEtapa = 'text-[#64748B]',
  onSelect,
}: {
  work: WorkOrder
  selo: React.ReactNode
  corEtapa?: string
  onSelect: () => void
}) {
  return (
    <div className="flex-1 min-w-[260px]">
      <div className="flex items-center gap-2 mb-1.5 flex-wrap">
        <span className="text-[10px] font-mono text-[#64748B]">{work.ref}</span>
        {selo}
      </div>
      <button
        onClick={onSelect}
        className="block text-left text-[14px] font-medium text-[#1F2937] truncate max-w-full cursor-pointer hover:text-[#8A6F14]"
      >
        {work.descricao || work.tipoName}
      </button>
      <div className="flex items-center gap-2 mt-2 flex-wrap">
        <NatureBadge natureza={work.natureza} />
        <span className="text-[11px] text-[#475569]">{work.clienteName}</span>
        <span className="text-[#D1D5DB]">·</span>
        <span className={`text-[11px] ${corEtapa}`}>
          {work.etapaAtual || '—'}
        </span>
      </div>
    </div>
  )
}

// Um selo pequeno com um ponto de cor (Por iniciar, Em processamento, Em espera)
function Selo({
  texto,
  fundo,
  ponto,
}: {
  texto: string
  fundo: string
  ponto: string
}) {
  return (
    <span
      className={`inline-flex items-center gap-1.5 px-2 py-1 rounded-md text-[9px] font-mono font-semibold uppercase tracking-wider ${fundo}`}
    >
      <span className={`w-1.5 h-1.5 rounded-full ${ponto}`} />
      {texto}
    </span>
  )
}

export default function OsMeusTrabalhos({ user, onSelectWork }: Props) {
  const [trabalhos, setTrabalhos] = useState<WorkOrder[]>([])
  const [aCarregar, setACarregar] = useState(true)
  const [erro, setErro] = useState('')
  const [versao, setVersao] = useState(0)
  const [aConcluir, setAConcluir] = useState<WorkOrder | null>(null)
  const [acao, setAcao] = useState<StepTransition['action']>('advance')
  // Evita enviar duas vezes o mesmo pedido (duplo clique)
  const aEnviar = useRef(false)
  const { show, ToastEl } = useToast()
  const recarregar = () => setVersao((v) => v + 1)

  // GET /trabalhos?abertos=true: os trabalhos das ordens que ainda não acabaram
  useEffect(() => {
    let atual = true
    pedido<TrabalhoApi[]>('GET', '/trabalhos?abertos=true')
      .then((lista) => {
        if (!atual) return
        setTrabalhos(lista.map(paraWorkOrder))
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

  // Envia um pedido à API e mostra o resultado num aviso
  const enviar = async (
    caminho: string,
    corpo: object | undefined,
    sucesso: string,
  ) => {
    if (aEnviar.current) return
    aEnviar.current = true
    try {
      await pedido('POST', caminho, corpo)
      show(sucesso)
      recarregar()
    } catch (causa) {
      show(
        causa instanceof Error ? causa.message : 'Não foi possível guardar.',
        'error',
      )
    } finally {
      aEnviar.current = false
    }
  }

  const iniciar = (work: WorkOrder) => {
    const etapa = etapaAtual(work)
    if (etapa)
      enviar(
        `/etapas-trabalho/${etapa.id}/assumir`,
        undefined,
        'Etapa iniciada',
      )
  }

  const retomar = (work: WorkOrder) =>
    enviar(
      `/ordens/${work.ordemId}/estado`,
      { estado: estadoAoRetomar(work) },
      'Trabalho retomado',
    )

  const abrirConclusao = (
    work: WorkOrder,
    escolha: StepTransition['action'],
  ) => {
    setAcao(escolha)
    setAConcluir(work)
  }

  // Os meus: primeiro os em curso, depois os por iniciar, depois os em espera;
  // dentro de cada grupo, do prazo mais próximo para o mais distante
  const emCurso = (w: WorkOrder) =>
    w.estadoOrdem === 'Em processamento' && !!etapaAtual(w)?.startedAt
  const porIniciar = (w: WorkOrder) =>
    emProducao(w) && !etapaAtual(w)?.startedAt
  const grupo = (w: WorkOrder) =>
    emCurso(w) ? 0 : porIniciar(w) ? 1 : w.estadoOrdem === 'Em espera' ? 2 : 3
  const meus = trabalhos
    .filter((w) => eMeu(w, user))
    .sort(
      (a, b) =>
        grupo(a) - grupo(b) ||
        (a.prazo ? new Date(a.prazo).getTime() : Infinity) -
          (b.prazo ? new Date(b.prazo).getTime() : Infinity),
    )

  return (
    <div className="flex-1 overflow-y-auto">
      {ToastEl}
      {aConcluir && (
        <StepCompletion
          key={aConcluir.id}
          work={aConcluir}
          user={user}
          initialAction={acao}
          onClose={() => setAConcluir(null)}
          onDone={() => {
            setAConcluir(null)
            recarregar()
            show('Etapa atualizada com sucesso')
          }}
        />
      )}
      <div className="p-4 md:p-7 max-w-[1500px] space-y-2.5">
        {aCarregar ? (
          <p role="status" className="text-[13px] text-[#64748B]">
            A carregar os trabalhos…
          </p>
        ) : erro ? (
          <ErrorState message={erro} onRetry={recarregar} />
        ) : meus.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-16 text-center bg-[#FFFFFF] border border-[#E5E7EB] rounded-xl">
            <AppIcon name="inbox" className="h-8 w-8 text-[#D1D5DB] mb-3" />
            <p className="text-[13px] text-[#6B7280] font-serif">
              Sem trabalhos atribuídos
            </p>
            <p className="text-[11px] text-[#9CA3AF] mt-1">
              As etapas disponíveis estão no Dashboard e nas Encomendas.
            </p>
          </div>
        ) : (
          meus.map((work) =>
            emCurso(work) ? (
              <div
                key={work.id}
                className="bg-emerald-50/35 border border-emerald-400/50 rounded-xl px-5 py-4"
              >
                <div className="flex items-center gap-4 flex-wrap">
                  <Cabecalho
                    work={work}
                    onSelect={() => onSelectWork(work.id)}
                    corEtapa="text-emerald-800"
                    selo={
                      <Selo
                        texto="Em processamento"
                        fundo="bg-emerald-50 text-emerald-800"
                        ponto="bg-emerald-500 animate-pulse"
                      />
                    }
                  />
                  <div className="flex items-center gap-2 flex-shrink-0">
                    {work.prazo && (
                      <DeadlineBadge prazo={work.prazo} status={work.status} />
                    )}
                    <button
                      onClick={() => abrirConclusao(work, 'standby')}
                      className="px-3.5 py-2.5 bg-[#FFFFFF] border border-[#D1D5DB] text-[#475569] rounded-lg text-[11px] font-semibold hover:border-amber-400 hover:text-amber-800 transition-colors cursor-pointer"
                    >
                      Standby
                    </button>
                    <button
                      onClick={() => abrirConclusao(work, 'advance')}
                      className="inline-flex items-center gap-2 px-4 py-2.5 bg-emerald-600 text-white rounded-lg text-[11px] font-semibold hover:bg-emerald-700 transition-colors cursor-pointer"
                    >
                      <AppIcon name="check" className="h-3.5 w-3.5" />
                      Concluir Etapa
                    </button>
                  </div>
                </div>
              </div>
            ) : (
              <div
                key={work.id}
                className="bg-[#FFFFFF] border border-[#E5E7EB] rounded-xl px-5 py-4 hover:border-[#C9A227]/30 transition-colors"
              >
                <div className="flex items-center gap-4 flex-wrap">
                  <Cabecalho
                    work={work}
                    onSelect={() => onSelectWork(work.id)}
                    selo={
                      porIniciar(work) ? (
                        <Selo
                          texto="Por iniciar"
                          fundo="bg-slate-100 text-slate-700"
                          ponto="bg-slate-400"
                        />
                      ) : work.estadoOrdem === 'Em espera' ? (
                        <Selo
                          texto="Em espera"
                          fundo="bg-orange-50 text-orange-800"
                          ponto="bg-orange-400"
                        />
                      ) : (
                        <StatusBadge
                          status={work.status}
                          stage={work.etapaAtual || '—'}
                        />
                      )
                    }
                  />
                  <div className="flex items-center gap-2 flex-shrink-0">
                    {work.prazo && (
                      <DeadlineBadge prazo={work.prazo} status={work.status} />
                    )}
                    {porIniciar(work) && (
                      <button
                        onClick={() => iniciar(work)}
                        className="inline-flex items-center gap-2 px-4 py-2.5 bg-[#C9A227] text-[#1F2937] rounded-lg text-[12px] font-semibold hover:bg-[#D4AF37] transition-colors cursor-pointer"
                      >
                        <AppIcon name="play" className="h-3 w-3" />
                        Iniciar Etapa
                      </button>
                    )}
                    {work.estadoOrdem === 'Em espera' && (
                      <button
                        onClick={() => retomar(work)}
                        className="inline-flex items-center gap-2 px-4 py-2.5 bg-[#C9A227] text-[#1F2937] rounded-lg text-[12px] font-semibold hover:bg-[#D4AF37] transition-colors cursor-pointer"
                      >
                        <AppIcon name="play" className="h-3 w-3" />
                        Retomar
                      </button>
                    )}
                  </div>
                </div>
              </div>
            ),
          )
        )}
      </div>
    </div>
  )
}
