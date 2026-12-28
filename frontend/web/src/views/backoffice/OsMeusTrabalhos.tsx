import { useEffect, useRef, useState } from 'react'
import type { User, WorkOrder } from '../../data'
import { pedido } from '../../api'
import { paraWorkOrder, type TrabalhoApi } from '../../conversoes'
import { Btn, ErrorState, StatusBadge, useToast } from '../../components/ui'
import { CartaoTrabalho, Selo } from '../../components/CartaoTrabalho'
import StepCompletion from '../../components/StepCompletion'
import { AppIcon } from '../../components/icons'
import type { StepTransition } from '../../workflow'
import {
  eMeu,
  emProducao,
  estadoAoRetomar,
  etapaAtual,
  podeStandby,
} from '../../workflow'

// "Os Meus Trabalhos" do colaborador: os trabalhos cuja etapa atual é dele
// (assumida por ele ou atribuída a ele). As mesmas regras da app:
// - em curso: Standby ou Concluir Etapa;
// - atribuída mas por começar: Iniciar Etapa;
// - em espera: Retomar.

interface Props {
  user: User
  onSelectWork: (id: string) => void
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
  const emCurso = (w: WorkOrder) => emProducao(w) && !!etapaAtual(w)?.startedAt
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
          meus.map((work) => (
            <CartaoTrabalho
              key={work.id}
              work={work}
              emCurso={emCurso(work)}
              onSelect={() => onSelectWork(work.id)}
              selo={
                emCurso(work) ? (
                  <Selo
                    texto="Em curso"
                    fundo="bg-emerald-50 text-emerald-800 dark-info-badge"
                    ponto="bg-emerald-500 animate-pulse dark-info-dot"
                  />
                ) : porIniciar(work) ? (
                  <Selo
                    texto="Por iniciar"
                    fundo="bg-slate-100 text-slate-700 dark-neutral-badge"
                    ponto="bg-slate-400"
                  />
                ) : work.estadoOrdem === 'Em espera' ? (
                  <Selo
                    texto="Em espera"
                    fundo="bg-orange-50 text-orange-800 dark-warning-badge"
                    ponto="bg-orange-400 dark-warning-dot"
                  />
                ) : (
                  <StatusBadge
                    status={work.status}
                    stage={work.etapaAtual || '—'}
                  />
                )
              }
            >
              {emCurso(work) && (
                <>
                  {podeStandby(work) && (
                    <Btn onClick={() => abrirConclusao(work, 'standby')}>
                      Standby
                    </Btn>
                  )}
                  <Btn
                    variant="primary"
                    onClick={() => abrirConclusao(work, 'advance')}
                  >
                    <AppIcon name="check" className="h-3.5 w-3.5" />
                    Concluir Etapa
                  </Btn>
                </>
              )}
              {porIniciar(work) && (
                <Btn variant="primary" onClick={() => iniciar(work)}>
                  <AppIcon name="play" className="h-3 w-3" />
                  Iniciar Etapa
                </Btn>
              )}
              {work.estadoOrdem === 'Em espera' && (
                <Btn variant="primary" onClick={() => retomar(work)}>
                  <AppIcon name="play" className="h-3 w-3" />
                  Retomar
                </Btn>
              )}
            </CartaoTrabalho>
          ))
        )}
      </div>
    </div>
  )
}
