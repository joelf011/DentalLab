import { useEffect, useState } from 'react'
import { pedido } from '../api'
import { Erro } from '../formularios'
import { Btn, Modal, Textarea } from './ui'

// Um pedido de alteração dos dados de uma clínica (GET /alteracoes-cliente).
// Os campos sem "_atual" são os pedidos: null quer dizer que esse campo não muda.
// Os "_atual" são os dados de hoje da clínica: só fazem sentido nos pedidos por decidir.
export interface AlteracaoApi {
  id: number
  cliente_id: number
  pedido_por: string
  data_pedido: string
  nome_atual: string
  morada_faturacao_atual: string | null
  email_atual: string | null
  telefone_atual: string | null
  nome: string | null
  morada_faturacao: string | null
  email: string | null
  telefone: string | null
  estado: 'pendente' | 'aprovado' | 'rejeitado'
  decidido_por: string | null
  data_decisao: string | null
  motivo_rejeicao: string | null
}

const campos = [
  ['nome', 'Nome'],
  ['email', 'E-mail'],
  ['telefone', 'Telefone'],
  ['morada_faturacao', 'Morada de faturação'],
] as const

const textoEstado = {
  pendente: 'Por decidir',
  aprovado: 'Aprovado',
  rejeitado: 'Rejeitado',
}

const corEstado = {
  pendente: 'bg-amber-50 text-amber-800 dark-warning-badge',
  aprovado: 'bg-emerald-50 text-emerald-800',
  rejeitado: 'bg-red-50 text-red-700 dark-error-badge',
}

function data(texto: string | null) {
  return texto ? new Date(texto).toLocaleString('pt-PT') : '—'
}

// Os pedidos de alteração de uma clínica: o Administrador aprova ou rejeita (com o motivo).
// onDecidido avisa quem usa o componente, para voltar a ler a clínica (os dados podem ter mudado).
export default function PedidosAlteracao({
  clienteId,
  onDecidido,
}: {
  clienteId: string
  onDecidido: () => void
}) {
  const [pedidos, setPedidos] = useState<AlteracaoApi[]>([])
  const [aCarregar, setACarregar] = useState(true)
  const [erro, setErro] = useState('')
  const [versao, setVersao] = useState(0)
  const [ocupado, setOcupado] = useState(false)
  const [aRejeitar, setARejeitar] = useState<AlteracaoApi | null>(null)
  const [motivo, setMotivo] = useState('')
  const [erroMotivo, setErroMotivo] = useState('')

  useEffect(() => {
    let atual = true
    pedido<AlteracaoApi[]>('GET', '/alteracoes-cliente')
      .then((lista) => {
        if (!atual) return
        setPedidos(lista.filter((p) => String(p.cliente_id) === clienteId))
        setErro('')
      })
      .catch((causa) => {
        if (atual)
          setErro(
            causa instanceof Error
              ? causa.message
              : 'Não foi possível carregar os pedidos.',
          )
      })
      .finally(() => {
        if (atual) setACarregar(false)
      })
    return () => {
      atual = false
    }
  }, [clienteId, versao])

  async function decidir(
    alteracao: AlteracaoApi,
    aprovar: boolean,
    motivoRejeicao = '',
  ) {
    if (ocupado) return
    setOcupado(true)
    setErro('')
    try {
      if (aprovar)
        await pedido('POST', `/alteracoes-cliente/${alteracao.id}/aprovar`)
      else
        await pedido('POST', `/alteracoes-cliente/${alteracao.id}/rejeitar`, {
          motivo_rejeicao: motivoRejeicao,
        })
      setARejeitar(null)
      setVersao((v) => v + 1)
      onDecidido()
    } catch (causa) {
      const mensagem =
        causa instanceof Error ? causa.message : 'Não foi possível decidir.'
      if (aprovar) setErro(mensagem)
      else setErroMotivo(mensagem)
    } finally {
      setOcupado(false)
    }
  }

  function confirmarRejeicao() {
    if (!aRejeitar) return
    if (!motivo.trim()) {
      setErroMotivo('Indique o motivo da rejeição.')
      return
    }
    void decidir(aRejeitar, false, motivo.trim())
  }

  if (aCarregar)
    return <p className="text-[12px] text-[#64748B]">A carregar pedidos...</p>

  return (
    <div className="space-y-3 max-w-3xl">
      <Erro texto={erro} />
      {aRejeitar && (
        <Modal
          title="Rejeitar pedido de alteração"
          subtitle={`Pedido de ${aRejeitar.pedido_por}`}
          onClose={() => setARejeitar(null)}
        >
          <div className="p-5 space-y-4">
            <Textarea
              label="Motivo da rejeição (a clínica vê-o)"
              value={motivo}
              onChange={(valor) => {
                setMotivo(valor)
                setErroMotivo('')
              }}
              rows={3}
            />
            <Erro texto={erroMotivo} />
            <div className="flex justify-end gap-3">
              <Btn variant="ghost" onClick={() => setARejeitar(null)}>
                Cancelar
              </Btn>
              <Btn
                variant="danger"
                disabled={ocupado}
                onClick={confirmarRejeicao}
              >
                {ocupado ? 'A rejeitar...' : 'Rejeitar'}
              </Btn>
            </div>
          </div>
        </Modal>
      )}
      {pedidos.length === 0 && (
        <p className="text-[12px] text-[#6B7280]">
          Esta clínica não fez pedidos de alteração.
        </p>
      )}
      {pedidos.map((p) => (
        <div
          key={p.id}
          className="bg-[#FFFFFF] border border-[#E5E7EB] rounded-sm p-4 space-y-3"
        >
          <div className="flex items-center gap-3">
            <span
              className={`px-2 py-0.5 rounded-sm text-[10px] font-mono uppercase tracking-wider ${corEstado[p.estado]}`}
            >
              {textoEstado[p.estado]}
            </span>
            <span className="text-[11px] text-[#64748B]">
              Pedido por {p.pedido_por} em {data(p.data_pedido)}
            </span>
          </div>
          <table className="w-full text-[12px]">
            <thead>
              <tr className="text-left text-[10px] font-mono uppercase tracking-wider text-[#6B7280]">
                <th className="py-1 font-normal">Campo</th>
                {p.estado === 'pendente' && (
                  <th className="py-1 font-normal">Atual</th>
                )}
                <th className="py-1 font-normal">Pedido</th>
              </tr>
            </thead>
            <tbody>
              {campos
                .filter(([chave]) => p[chave] !== null)
                .map(([chave, rotulo]) => (
                  <tr key={chave} className="border-t border-[#E5E7EB]">
                    <td className="py-1.5 text-[#64748B]">{rotulo}</td>
                    {p.estado === 'pendente' && (
                      <td className="py-1.5 text-[#64748B]">
                        {p[`${chave}_atual`] || '—'}
                      </td>
                    )}
                    <td className="py-1.5 text-[#1F2937] font-medium">
                      {p[chave]}
                    </td>
                  </tr>
                ))}
            </tbody>
          </table>
          {p.estado === 'pendente' ? (
            <div className="flex justify-end gap-2">
              <Btn
                size="sm"
                variant="ghost"
                disabled={ocupado}
                onClick={() => {
                  setMotivo('')
                  setErroMotivo('')
                  setARejeitar(p)
                }}
              >
                Rejeitar
              </Btn>
              <Btn
                size="sm"
                variant="primary"
                disabled={ocupado}
                onClick={() => void decidir(p, true)}
              >
                Aprovar
              </Btn>
            </div>
          ) : (
            <p className="text-[11px] text-[#64748B]">
              {textoEstado[p.estado]} por {p.decidido_por ?? '—'} em{' '}
              {data(p.data_decisao)}
              {p.motivo_rejeicao ? ` · Motivo: ${p.motivo_rejeicao}` : ''}
            </p>
          )}
        </div>
      ))}
    </div>
  )
}
