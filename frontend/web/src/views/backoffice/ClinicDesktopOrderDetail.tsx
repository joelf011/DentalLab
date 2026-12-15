import ClientConversation from '../../components/ClientConversation'
import { ListaFicheiros } from '../../components/Anexos'
import OrderTimeline from '../../components/OrderTimeline'
import { useEffect, useState } from 'react'
import { NatureBadge } from '../../components/ui'
import EstadoOrdemBadge from '../../components/EstadoOrdemBadge'
import ImprimirOrdem from '../../components/FolhaOrdem'
import { coresDoEstado, estadoClinica, type EstadoClinica } from '../../estados'
import { enderecoFicheiro, pedido } from '../../api'
import {
  formatarDia,
  paraHistorico,
  type FicheiroApi,
  type OrdemApi,
} from '../../conversoes'

type DetailTab =
  'resumo' | 'progresso' | 'informacao' | 'ficheiros' | 'historico'

interface ClinicDesktopOrderDetailProps {
  orderId: string // id da ordem de trabalho
  utilizadorId: string // quem tem sessão: pode apagar os ficheiros que enviou
  onBack: () => void
}

const TABS: { id: DetailTab; label: string }[] = [
  { id: 'resumo', label: 'Resumo' },
  { id: 'progresso', label: 'Progresso' },
  { id: 'informacao', label: 'Notas' },
  { id: 'ficheiros', label: 'Ficheiros' },
  { id: 'historico', label: 'Histórico' },
]

// O progresso que a clínica vê: o estado resumido (estados.ts), com a cor da app
const PERCENTAGEM: Record<EstadoClinica, number> = {
  Iniciar: 10,
  Processamento: 35,
  Concluído: 100,
  Rejeitado: 100,
}

function getMacroState(estado: string) {
  const resumo = estadoClinica(estado)
  return {
    label: resumo,
    percentage: PERCENTAGEM[resumo],
    bar: coresDoEstado(estado, true).barra,
  }
}

const UPPER_TEETH = [
  18, 17, 16, 15, 14, 13, 12, 11, 21, 22, 23, 24, 25, 26, 27, 28,
]
const LOWER_TEETH = [
  48, 47, 46, 45, 44, 43, 42, 41, 31, 32, 33, 34, 35, 36, 37, 38,
]

function ToothIllustration({
  tooth,
  selected,
  lower,
}: {
  tooth: number
  selected: boolean
  lower?: boolean
}) {
  const position = tooth % 10
  const type =
    position <= 2
      ? 'incisor'
      : position === 3
        ? 'canine'
        : position <= 5
          ? 'premolar'
          : 'molar'
  const paths = {
    incisor:
      'M9 3 C9 3 10.5 1.5 12 1.5 C13.5 1.5 15 3 15 3 L15.5 18 C19 20 20.5 25 19.5 32 C18.5 39 16 42 12 42 C8 42 5.5 39 4.5 32 C3.5 25 5 20 8.5 18 Z',
    canine:
      'M10 2 C10.5 0.5 13.5 0.5 14 2 L15.5 20 C19 22 20 27 18.5 33 C17 39 14.5 42 12 43 C9.5 42 7 39 5.5 33 C4 27 5 22 8.5 20 Z',
    premolar:
      'M6.5 4 C7 1.5 9 1 10.5 3 L12 15 L13.5 3 C15 1 17 1.5 17.5 4 L16.5 19 C20 21 21 26 19.5 33 C18 39 15.5 42 12 42 C8.5 42 6 39 4.5 33 C3 26 4 21 7.5 19 Z',
    molar:
      'M4 5 C4.5 2 7 1 8.5 4 L10 15 L11 3 C11.5 1 13 1 13.5 3 L14.5 15 L16 4 C17.5 1 20 2 20 5 L18.5 20 C21.5 23 22 28 20.5 34 C19 40 16 42 12 42 C8 42 5 40 3.5 34 C2 28 2.5 23 5.5 20 Z',
  }

  return (
    <div className="flex-1 min-w-0 max-w-9 flex flex-col items-center">
      {!lower && (
        <span
          className={`text-[8px] font-mono mb-1 ${
            selected ? 'text-[#8A6F14] font-semibold' : 'text-[#9CA3AF]'
          }`}
        >
          {tooth}
        </span>
      )}
      <svg
        viewBox="0 0 24 44"
        className="w-full h-11 overflow-visible"
        aria-label={`Dente ${tooth}`}
      >
        <g transform={lower ? 'rotate(180 12 22)' : undefined}>
          <path
            d={paths[type]}
            fill={selected ? '#E7C95D' : '#FFFEF8'}
            stroke={selected ? '#9A7A16' : '#CBD5E1'}
            strokeWidth={selected ? '1.5' : '1.1'}
            strokeLinejoin="round"
          />
          <path
            d={
              type === 'molar'
                ? 'M6.5 25 C9 23 15 23 17.5 25 M7 31 C10 29 14 29 17 31'
                : 'M7.5 26 C10 24.5 14 24.5 16.5 26'
            }
            fill="none"
            stroke={selected ? '#B58F1E' : '#E2E8F0'}
            strokeWidth="0.8"
            strokeLinecap="round"
          />
        </g>
      </svg>
      {lower && (
        <span
          className={`text-[8px] font-mono mt-1 ${
            selected ? 'text-[#8A6F14] font-semibold' : 'text-[#9CA3AF]'
          }`}
        >
          {tooth}
        </span>
      )}
    </div>
  )
}

export function VisualOdontogram({
  selectedTeeth,
}: {
  selectedTeeth: number[]
}) {
  return (
    <div className="rounded-xl border border-[#E5E7EB] bg-gradient-to-b from-[#FFFFFF] to-[#F9FAFB] p-3 sm:p-5">
      <div className="flex items-end justify-center gap-0.5">
        {UPPER_TEETH.map((tooth) => (
          <ToothIllustration
            key={tooth}
            tooth={tooth}
            selected={selectedTeeth.includes(tooth)}
          />
        ))}
      </div>
      <div className="flex items-center gap-3 my-3">
        <div className="h-px flex-1 bg-gradient-to-r from-transparent via-[#D1D5DB] to-[#D1D5DB]" />
        <span className="text-[8px] font-mono text-[#9CA3AF] uppercase tracking-widest">
          Linha oclusal
        </span>
        <div className="h-px flex-1 bg-gradient-to-l from-transparent via-[#D1D5DB] to-[#D1D5DB]" />
      </div>
      <div className="flex items-start justify-center gap-0.5">
        {LOWER_TEETH.map((tooth) => (
          <ToothIllustration
            key={tooth}
            tooth={tooth}
            selected={selectedTeeth.includes(tooth)}
            lower
          />
        ))}
      </div>
      <div className="flex items-center justify-between flex-wrap gap-x-4 gap-y-2 mt-5 pt-4 border-t border-[#E5E7EB]">
        <div className="flex items-center gap-2">
          <span className="w-3 h-3 rounded-sm bg-[#E7C95D] border border-[#9A7A16]" />
          <span className="text-[10px] text-[#64748B]">
            Dentes associados ao trabalho
          </span>
        </div>
        <span className="text-[10px] font-mono text-[#8A6F14]">
          {selectedTeeth.length > 0
            ? [...selectedTeeth].sort((a, b) => a - b).join(', ')
            : 'Sem dentes selecionados'}
        </span>
      </div>
    </div>
  )
}

function DataField({
  label,
  value,
  mono,
}: {
  label: string
  value: string | number
  mono?: boolean
}) {
  return (
    <div className="space-y-1">
      <p className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider">
        {label}
      </p>
      <p
        className={`text-[13px] text-[#1F2937] ${
          mono ? 'font-mono font-semibold' : ''
        }`}
      >
        {value || '—'}
      </p>
    </div>
  )
}

function SummaryCard({
  title,
  children,
}: {
  title: string
  children: React.ReactNode
}) {
  return (
    <section className="bg-[#FFFFFF] border border-[#E5E7EB] rounded-xl p-4 sm:p-6 min-w-0">
      <p className="text-[13px] font-semibold text-[#1F2937] mb-5">{title}</p>
      {children}
    </section>
  )
}

export default function ClinicDesktopOrderDetail({
  orderId,
  utilizadorId,
  onBack,
}: ClinicDesktopOrderDetailProps) {
  const [activeTab, setActiveTab] = useState<DetailTab>('resumo')
  const [order, setOrder] = useState<OrdemApi | null>(null)
  const [ficheiros, setFicheiros] = useState<FicheiroApi[]>([])
  const [erro, setErro] = useState('')
  const [aImprimir, setAImprimir] = useState(false)
  // Sobe quando se envia uma nota com anexos: volta a ler os ficheiros
  const [versao, setVersao] = useState(0)

  // GET /ordens/:id (com os trabalhos) e GET /ordens/:id/ficheiros.
  // Uma ordem de outra clínica dá 404: a mensagem da API aparece no lugar do detalhe.
  useEffect(() => {
    Promise.all([
      pedido<OrdemApi>('GET', `/ordens/${orderId}`),
      pedido<FicheiroApi[]>('GET', `/ordens/${orderId}/ficheiros`),
    ])
      .then(([ordem, lista]) => {
        setOrder(ordem)
        setFicheiros(lista)
      })
      .catch((causa: Error) => setErro(causa.message))
  }, [orderId, versao])

  if (erro || !order) {
    return (
      <div className="flex-1 flex flex-col items-center justify-center gap-4 p-7">
        <p
          role={erro ? 'alert' : undefined}
          className="text-[13px] text-[#64748B] text-center"
        >
          {erro || 'A carregar a encomenda…'}
        </p>
        <button
          onClick={onBack}
          className="text-[12px] text-[#8A6F14] hover:underline"
        >
          ← Voltar às encomendas
        </button>
      </div>
    )
  }

  const macroState = getMacroState(order.estado)
  const deadline = order.prazo_entrega
    ? formatarDia(order.prazo_entrega)
    : 'A definir'
  const tipos = order.trabalhos.map((t) => t.tipo_trabalho).join(', ')

  return (
    <div className="flex-1 overflow-y-auto">
      <div className="min-w-0">
        <div className="bg-[#FFFFFF] border-b border-[#E5E7EB] px-5 md:px-7 py-5">
          <div className="max-w-[1280px]">
            <button
              onClick={onBack}
              className="inline-flex items-center gap-2 text-[11px] text-[#64748B] hover:text-[#1F2937] transition-colors mb-4"
            >
              <span>←</span>
              Voltar às encomendas
            </button>

            <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-5">
              <div className="flex items-center gap-4 min-w-0 flex-wrap">
                <div>
                  <p className="text-[10px] font-mono text-[#64748B] uppercase tracking-wider">
                    Encomenda
                  </p>
                  <p className="text-[22px] font-serif text-[#1F2937] mt-0.5">
                    {order.referencia}
                  </p>
                </div>
                <EstadoOrdemBadge estado={order.estado} paraClinica />
              </div>

              <div className="flex items-center gap-5 flex-wrap lg:justify-end">
                <div>
                  <p className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider">
                    Tipo de Trabalho
                  </p>
                  <p className="text-[13px] font-medium text-[#1F2937] mt-0.5 break-words">
                    {tipos || '—'}
                  </p>
                </div>
                <div className="h-8 w-px bg-[#E5E7EB] hidden sm:block" />
                <span className="text-[12px] font-mono text-[#64748B]">
                  Prazo: {deadline}
                </span>
                <button
                  onClick={() => setAImprimir(true)}
                  disabled={aImprimir}
                  className="min-h-9 px-3 py-1.5 border border-[#E5E7EB] rounded-md text-[12px] font-semibold text-[#475569] hover:border-[#C9A227] hover:text-[#1F2937] disabled:opacity-40 transition-colors"
                >
                  Imprimir
                </button>
              </div>
            </div>
          </div>
        </div>

        <div className="bg-[#FFFFFF] border-b border-[#E5E7EB] px-5 md:px-7">
          <nav className="max-w-[1280px] flex items-center gap-8 overflow-x-auto">
            {TABS.map((tab) => (
              <button
                key={tab.id}
                onClick={() => setActiveTab(tab.id)}
                className={`flex-shrink-0 py-4 text-[12px] font-medium border-b-2 transition-colors ${
                  activeTab === tab.id
                    ? 'border-[#C9A227] text-[#8A6F14]'
                    : 'border-transparent text-[#64748B] hover:text-[#1F2937]'
                }`}
              >
                {tab.label}
              </button>
            ))}
          </nav>
        </div>

        <div className="px-5 md:px-7 py-7 max-w-[1280px]">
          {activeTab === 'resumo' && (
            <div className="grid grid-cols-1 xl:grid-cols-[minmax(320px,0.8fr)_minmax(0,1.2fr)] gap-5 items-start">
              <div className="space-y-5 min-w-0">
                <SummaryCard title="Detalhes Médicos">
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-x-8 gap-y-6">
                    <div className="space-y-1 sm:col-span-2">
                      <p className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider">
                        Natureza da encomenda
                      </p>
                      <NatureBadge
                        natureza={
                          order.natureza === 'DIGITAL' ? 'digital' : 'fisico'
                        }
                      />
                    </div>
                    <DataField
                      label="Médico"
                      value={order.nome_medico_responsavel}
                    />
                    <DataField
                      label="Paciente"
                      value={order.nome_paciente ?? ''}
                      mono
                    />
                    <DataField
                      label="Idade"
                      value={
                        order.idade_paciente !== null
                          ? `${order.idade_paciente} anos`
                          : ''
                      }
                    />
                    <DataField
                      label="Sexo"
                      value={
                        order.sexo_paciente === 'M'
                          ? 'Masculino'
                          : order.sexo_paciente === 'F'
                            ? 'Feminino'
                            : ''
                      }
                    />
                    <DataField
                      label="Próxima consulta"
                      value={
                        order.data_proxima_consulta
                          ? formatarDia(order.data_proxima_consulta)
                          : ''
                      }
                    />
                    <DataField label="Prazo" value={deadline} mono />
                  </div>
                  {order.observacoes && (
                    <div className="mt-6 pt-5 border-t border-[#E5E7EB]">
                      <p className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider mb-1">
                        Observações
                      </p>
                      <p className="text-[13px] text-[#475569] leading-relaxed whitespace-pre-wrap break-words">
                        {order.observacoes}
                      </p>
                    </div>
                  )}
                  {(order.motivo_rejeicao ||
                    (order.estado === 'Em espera' && order.motivo_espera)) && (
                    <div className="mt-6 pt-5 border-t border-[#E5E7EB]">
                      <p className="text-[10px] font-mono text-[#6B7280] uppercase tracking-wider mb-1">
                        {order.motivo_rejeicao
                          ? 'Motivo da rejeição'
                          : 'Motivo da espera'}
                      </p>
                      <p className="text-[13px] text-[#475569] break-words">
                        {order.motivo_rejeicao ?? order.motivo_espera}
                      </p>
                    </div>
                  )}
                </SummaryCard>

                <SummaryCard title="Ficheiros">
                  {ficheiros.length === 0 ? (
                    <p className="text-[13px] text-[#64748B]">
                      Esta encomenda não tem ficheiros.
                    </p>
                  ) : (
                    <ul className="divide-y divide-[#E5E7EB]">
                      {ficheiros.map((ficheiro) => (
                        <li
                          key={ficheiro.id}
                          className="flex items-center justify-between gap-3 py-2.5"
                        >
                          <div className="min-w-0">
                            <a
                              href={enderecoFicheiro(ficheiro.id)}
                              target="_blank"
                              rel="noreferrer"
                              className="block text-[13px] text-[#8A6F14] hover:underline truncate"
                            >
                              {ficheiro.nome}
                            </a>
                            <p className="text-[11px] text-[#64748B]">
                              {ficheiro.tipo} · {ficheiro.carregado_por} ·{' '}
                              {new Date(
                                ficheiro.data_carregamento,
                              ).toLocaleDateString('pt-PT')}
                            </p>
                          </div>
                          <a
                            href={enderecoFicheiro(ficheiro.id)}
                            download={ficheiro.nome}
                            className="flex-shrink-0 text-[11px] font-semibold text-[#8A6F14] hover:underline"
                          >
                            Descarregar
                          </a>
                        </li>
                      ))}
                    </ul>
                  )}
                </SummaryCard>
              </div>

              <div className="space-y-5 min-w-0">
                {order.trabalhos.map((trabalho, indice) => (
                  <SummaryCard
                    key={trabalho.id}
                    title={
                      order.trabalhos.length > 1
                        ? `Trabalho ${indice + 1} de ${order.trabalhos.length}`
                        : 'Trabalho e Odontograma'
                    }
                  >
                    <div className="flex items-center gap-2 mb-5 flex-wrap">
                      <span className="text-[12px] text-[#475569]">
                        {trabalho.tipo_trabalho}
                      </span>
                      {trabalho.cor && (
                        <span className="text-[12px] font-mono text-[#475569]">
                          · Cor {trabalho.cor}
                        </span>
                      )}
                    </div>
                    <VisualOdontogram selectedTeeth={trabalho.dentes} />
                  </SummaryCard>
                ))}
              </div>
            </div>
          )}

          {activeTab === 'progresso' && (
            <div className="max-w-5xl">
              <SummaryCard title="Progresso da Encomenda">
                <div className="flex items-end justify-between gap-4 mb-8">
                  <div>
                    <p className="text-[10px] font-mono text-[#64748B] uppercase tracking-wider">
                      Estado atual
                    </p>
                    <p className="text-[26px] font-semibold text-[#1F2937] mt-1">
                      {macroState.label}{' '}
                      <span className="text-[#8A6F14]">
                        {macroState.percentage}%
                      </span>
                    </p>
                  </div>
                </div>
                <div className="h-4 w-full bg-[#E5E7EB] rounded-full overflow-hidden shadow-inner">
                  <div
                    className={`h-full rounded-full ${macroState.bar}`}
                    style={{ width: `${macroState.percentage}%` }}
                  />
                </div>
                <div className="flex justify-between mt-3">
                  <span className="text-[10px] text-[#64748B]">
                    Encomenda recebida
                  </span>
                  <span className="text-[10px] text-[#64748B]">Conclusão</span>
                </div>
              </SummaryCard>
            </div>
          )}

          {activeTab === 'informacao' && (
            <div className="max-w-5xl">
              <ClientConversation
                ordemId={order.id}
                lado="clinica"
                onFicheirosMudaram={() => setVersao((v) => v + 1)}
              />
            </div>
          )}
          {activeTab === 'ficheiros' && (
            <div className="max-w-5xl">
              <SummaryCard title="Ficheiros da encomenda">
                <p className="text-[12px] text-[#64748B] mb-3">
                  Os ficheiros enviados com a encomenda e os anexos das notas,
                  seus e do laboratório.
                </p>
                <ListaFicheiros
                  ficheiros={ficheiros}
                  vazio="Esta encomenda não tem ficheiros."
                  quemSou={{ id: utilizadorId, admin: false }}
                  onApagado={() => setVersao((v) => v + 1)}
                />
              </SummaryCard>
            </div>
          )}
          {activeTab === 'historico' && (
            <SummaryCard title="Histórico da Encomenda">
              <OrderTimeline events={paraHistorico(order)} />
            </SummaryCard>
          )}
          {aImprimir && (
            <ImprimirOrdem ordem={order} onFim={() => setAImprimir(false)} />
          )}
        </div>
      </div>
    </div>
  )
}
