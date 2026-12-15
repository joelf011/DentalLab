import { useEffect, useState, type FormEvent } from 'react'
import { pedido } from '../api'
import type { ClienteApi } from '../conversoes'
import { Erro, useFormulario } from '../formularios'
import type { AlteracaoApi } from './PedidosAlteracao'

// Na Conta da clínica (site): pedir ao laboratório para alterar os dados da clínica.
// O pedido fica à espera do Administrador (Clientes → Pedidos de alteração), como na app.
// GET /alteracoes-cliente devolve só os pedidos desta clínica, do mais recente para o mais antigo.

const campos = [
  ['nome', 'Nome da clínica'],
  ['email', 'E-mail'],
  ['telefone', 'Telefone'],
  ['morada_faturacao', 'Morada de faturação'],
] as const

type Campo = (typeof campos)[number][0]

const textoEstado = {
  pendente: 'À espera de aprovação do laboratório',
  aprovado: 'Aprovado',
  rejeitado: 'Rejeitado',
}

export default function PedidoAlteracaoClinica({
  clinica,
}: {
  clinica: ClienteApi
}) {
  const [ultimo, setUltimo] = useState<AlteracaoApi | null>(null)
  const [versao, setVersao] = useState(0)
  const [aberto, setAberto] = useState(false)
  const [enviado, setEnviado] = useState(false)
  const { erros, setErros, ocupado, executar } = useFormulario()
  const atuais: Record<Campo, string> = {
    nome: clinica.nome,
    email: clinica.email ?? '',
    telefone: clinica.telefone ?? '',
    morada_faturacao: clinica.morada_faturacao ?? '',
  }
  const [valores, setValores] = useState(atuais)

  useEffect(() => {
    let atual = true
    pedido<AlteracaoApi[]>('GET', '/alteracoes-cliente')
      .then((lista) => {
        if (atual) setUltimo(lista[0] ?? null)
      })
      .catch(() => {
        // Sem o último pedido, o botão aparece na mesma
      })
    return () => {
      atual = false
    }
  }, [versao])

  const pendente = ultimo?.estado === 'pendente'

  // As mesmas regras da API; só vão os campos que mudaram
  function submit(event: FormEvent) {
    event.preventDefault()
    const corpo: Partial<Record<Campo, string>> = {}
    for (const [chave] of campos) {
      const valor = valores[chave].trim()
      if (valor !== atuais[chave]) corpo[chave] = valor
    }
    const problemas: Record<string, string> = {}
    if (!Object.keys(corpo).length)
      problemas.geral = 'Altere pelo menos um dos dados.'
    if (corpo.nome !== undefined && (!corpo.nome || corpo.nome.length > 150))
      problemas.nome = 'Indique um nome com 1 a 150 caracteres.'
    if (corpo.email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(corpo.email))
      problemas.email = 'Indique um e-mail válido.'
    if (corpo.telefone && corpo.telefone.length > 20)
      problemas.telefone = 'O telefone tem no máximo 20 caracteres.'
    if (corpo.morada_faturacao && corpo.morada_faturacao.length > 255)
      problemas.morada_faturacao = 'A morada tem no máximo 255 caracteres.'
    for (const [chave] of campos)
      if (corpo[chave] === '' && chave !== 'nome')
        problemas[chave] = 'Este campo não pode ficar vazio.'
    if (Object.keys(problemas).length) {
      setErros(problemas)
      return
    }
    executar(async () => {
      await pedido('POST', '/alteracoes-cliente', corpo)
      setAberto(false)
      setEnviado(true)
      setVersao((v) => v + 1)
    })
  }

  return (
    <div className="bg-[#FFFFFF] border border-[#E5E7EB] rounded-xl p-5 space-y-4">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <p className="text-[14px] font-semibold text-[#1F2937]">
            Alteração dos dados
          </p>
          <p className="text-[12px] text-[#64748B] mt-1">
            Os dados da clínica só mudam depois de o laboratório aprovar o
            pedido.
          </p>
        </div>
        {!aberto && (
          <button
            onClick={() => {
              setValores(atuais)
              setErros({})
              setEnviado(false)
              setAberto(true)
            }}
            disabled={pendente}
            title={pendente ? 'Já tem um pedido à espera de aprovação.' : ''}
            className="min-h-10 px-4 rounded-lg bg-[var(--gold)] text-[#181B20] text-[13px] font-semibold disabled:opacity-40"
          >
            Pedir alteração dos dados
          </button>
        )}
      </div>

      {enviado && (
        <p role="status" className="text-[12px] text-[var(--gold-ink)]">
          Pedido enviado. O laboratório vai analisá-lo.
        </p>
      )}

      {ultimo && !aberto && (
        <div className="rounded-lg bg-[#F9FAFB] border border-[#E5E7EB] p-3 text-[12px] text-[#475569] space-y-1">
          <p>
            <strong>Último pedido:</strong> {textoEstado[ultimo.estado]} ·{' '}
            {new Date(ultimo.data_pedido).toLocaleDateString('pt-PT')}
          </p>
          {campos
            .filter(([chave]) => ultimo[chave] !== null)
            .map(([chave, rotulo]) => (
              <p key={chave}>
                {rotulo}: {ultimo[chave]}
              </p>
            ))}
          {ultimo.motivo_rejeicao && (
            <p className="text-red-700">Motivo: {ultimo.motivo_rejeicao}</p>
          )}
        </div>
      )}

      {aberto && (
        <form onSubmit={submit} noValidate className="space-y-3">
          {campos.map(([chave, rotulo]) => (
            <label key={chave} className="block text-[12px] text-[#1F2937]">
              <span className="block mb-1.5 font-medium">{rotulo}</span>
              <input
                type={chave === 'email' ? 'email' : 'text'}
                value={valores[chave]}
                onChange={(e) =>
                  setValores((anteriores) => ({
                    ...anteriores,
                    [chave]: e.target.value,
                  }))
                }
                aria-invalid={Boolean(erros[chave])}
                className="w-full min-h-10 px-3 py-2 rounded-lg border border-[#E5E7EB] bg-white text-[13px] focus:outline-2 focus:outline-[var(--gold)]"
              />
              <Erro texto={erros[chave]} />
            </label>
          ))}
          <p className="text-[11px] text-[#64748B]">
            O NIF não se pode alterar aqui: fale com o laboratório.
          </p>
          <Erro texto={erros.geral} />
          <div className="flex justify-end gap-3">
            <button
              type="button"
              onClick={() => setAberto(false)}
              className="min-h-10 px-4 text-[13px] text-[#64748B]"
            >
              Cancelar
            </button>
            <button
              type="submit"
              disabled={ocupado}
              className="min-h-10 px-5 rounded-lg bg-[var(--gold)] text-[#181B20] text-[13px] font-semibold disabled:opacity-50"
            >
              {ocupado ? 'A enviar...' : 'Enviar pedido'}
            </button>
          </div>
        </form>
      )}
    </div>
  )
}
