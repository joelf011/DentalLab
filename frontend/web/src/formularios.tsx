import { useCallback, useRef, useState } from 'react'
import { ErroApi } from './api'

export function useFormulario() {
  const [erros, setErros] = useState<Record<string, string>>({})
  const [ocupado, setOcupado] = useState(false)
  const bloqueado = useRef(false)
  const falha = useCallback((erro: unknown) => {
    const lista: Record<string, string> = {
      geral:
        erro instanceof Error
          ? erro.message
          : 'Não foi possível concluir o pedido.',
    }
    if (erro instanceof ErroApi) {
      for (const detalhe of erro.detalhes) {
        const chave = detalhe.campo.replace(/(dentes|etapas)\[\d+\]$/, '$1')
        lista[chave] = detalhe.problema
      }
    }
    setErros(lista)
    return lista
  }, [])
  async function executar(acao: () => Promise<void>) {
    if (bloqueado.current) return
    bloqueado.current = true
    setOcupado(true)
    setErros({})
    try {
      await acao()
    } catch (erro) {
      falha(erro)
    } finally {
      bloqueado.current = false
      setOcupado(false)
    }
  }
  return { erros, setErros, ocupado, executar, falha }
}
export function Erro({ texto }: { texto?: string }) {
  return texto ? (
    <p role="alert" className="text-sm text-red-700">
      {texto}
    </p>
  ) : null
}
export const campo =
  'w-full rounded-lg border border-[var(--line)] bg-white p-3 text-sm text-[var(--ink)]'
export const acao =
  'px-4 py-2 rounded-lg bg-[var(--gold)] text-sm text-[var(--ink)] disabled:opacity-50'
