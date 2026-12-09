import { useEffect, useRef, useState } from 'react'
import { pedido } from '../api'
import type { NotificacaoApi } from '../conversoes'
import { AppIcon } from './icons'

// Sino das notificações, na barra de cima (os três perfis).
// As notificações criam-se sozinhas na BD: a clínica recebe as mudanças de estado das suas
// encomendas e as mensagens do laboratório; os administradores, as encomendas novas e as
// mensagens das clínicas.
// GET /notificacoes (as 100 mais recentes), POST /notificacoes/:id/lida e POST /notificacoes/lidas.

// De quanto em quanto tempo se volta a perguntar à API se há notificações novas: 1 minuto
const INTERVALO = 60 * 1000

export default function DesktopNotifications() {
  const [notificacoes, setNotificacoes] = useState<NotificacaoApi[]>([])
  const [aberto, setAberto] = useState(false)
  const [erro, setErro] = useState('')
  const caixa = useRef<HTMLDivElement>(null)

  // Pede as notificações à API (ao abrir o site, de minuto a minuto e ao abrir o sino)
  function carregar() {
    pedido<NotificacaoApi[]>('GET', '/notificacoes')
      .then((lista) => {
        setNotificacoes(lista)
        setErro('')
      })
      .catch((falha: Error) => setErro(falha.message))
  }

  useEffect(() => {
    carregar()
    const relogio = setInterval(carregar, INTERVALO)
    return () => clearInterval(relogio)
  }, [])

  // Fecha a lista com um clique fora dela ou com a tecla Escape
  useEffect(() => {
    if (!aberto) return
    const cliqueFora = (evento: MouseEvent) => {
      if (!caixa.current?.contains(evento.target as Node)) setAberto(false)
    }
    const tecla = (evento: KeyboardEvent) => {
      if (evento.key === 'Escape') setAberto(false)
    }
    document.addEventListener('mousedown', cliqueFora)
    document.addEventListener('keydown', tecla)
    return () => {
      document.removeEventListener('mousedown', cliqueFora)
      document.removeEventListener('keydown', tecla)
    }
  }, [aberto])

  function abrirOuFechar() {
    if (!aberto) carregar()
    setAberto(!aberto)
  }

  // Marca uma notificação como lida (na API e no ecrã)
  async function marcarLida(notificacao: NotificacaoApi) {
    if (notificacao.lida) return
    try {
      await pedido('POST', `/notificacoes/${notificacao.id}/lida`)
      setNotificacoes((atuais) =>
        atuais.map((n) => (n.id === notificacao.id ? { ...n, lida: true } : n)),
      )
    } catch (falha) {
      setErro((falha as Error).message)
    }
  }

  async function marcarTodasLidas() {
    try {
      await pedido('POST', '/notificacoes/lidas')
      setNotificacoes((atuais) => atuais.map((n) => ({ ...n, lida: true })))
    } catch (falha) {
      setErro((falha as Error).message)
    }
  }

  const porLer = notificacoes.filter((n) => !n.lida).length

  return (
    <div ref={caixa} className="relative">
      <button
        type="button"
        onClick={abrirOuFechar}
        aria-expanded={aberto}
        aria-label={
          porLer > 0 ? `Notificações: ${porLer} por ler` : 'Notificações'
        }
        title="Notificações"
        className="relative flex h-9 w-9 items-center justify-center rounded-md border border-[var(--line)] bg-[var(--surface)] text-[var(--ink)] hover:border-[var(--gold)]"
      >
        <AppIcon name="bell" className="h-4 w-4" />
        {porLer > 0 && (
          <span className="absolute -top-1.5 -right-1.5 min-w-[18px] rounded-full bg-[var(--gold)] px-1 text-center text-[10px] font-bold leading-[18px] text-[#181B20]">
            {porLer > 99 ? '99+' : porLer}
          </span>
        )}
      </button>

      {aberto && (
        <div className="absolute right-0 top-11 z-40 w-[360px] max-w-[calc(100vw-2rem)] rounded-lg border border-[var(--line)] bg-[var(--surface)] text-[var(--ink)] shadow-[var(--shadow)]">
          <div className="flex items-center justify-between gap-3 border-b border-[var(--line)] px-4 py-3">
            <p className="text-[13px] font-semibold">
              Notificações
              {porLer > 0 && (
                <span className="ml-2 text-[11px] font-normal text-[var(--gold-ink)]">
                  {porLer === 1 ? '1 por ler' : `${porLer} por ler`}
                </span>
              )}
            </p>
            {porLer > 0 && (
              <button
                type="button"
                onClick={marcarTodasLidas}
                className="text-[11px] text-[var(--gold-ink)] hover:opacity-80"
              >
                Marcar todas como lidas
              </button>
            )}
          </div>

          {erro && (
            <p role="alert" className="px-4 py-3 text-[12px] text-red-600">
              {erro}
            </p>
          )}

          <ul className="max-h-[420px] overflow-y-auto">
            {!erro && notificacoes.length === 0 && (
              <li className="px-4 py-6 text-center text-[12px] text-[var(--muted)]">
                Sem notificações.
              </li>
            )}
            {notificacoes.map((notificacao) => (
              <li key={notificacao.id}>
                <button
                  type="button"
                  onClick={() => marcarLida(notificacao)}
                  className={`flex w-full gap-3 border-b border-[var(--line)] px-4 py-3 text-left last:border-b-0 ${
                    notificacao.lida
                      ? 'cursor-default'
                      : 'bg-[var(--gold-soft)] hover:opacity-90'
                  }`}
                >
                  <span
                    aria-hidden="true"
                    className={`mt-1.5 h-2 w-2 flex-shrink-0 rounded-full ${
                      notificacao.lida ? 'bg-transparent' : 'bg-[var(--gold)]'
                    }`}
                  />
                  <span className="min-w-0">
                    <span className="block text-[12px] leading-snug">
                      {notificacao.mensagem}
                    </span>
                    <time
                      dateTime={notificacao.data_criacao}
                      className="mt-1 block text-[10px] text-[var(--muted)]"
                    >
                      {new Date(notificacao.data_criacao).toLocaleString(
                        'pt-PT',
                        {
                          day: '2-digit',
                          month: 'short',
                          hour: '2-digit',
                          minute: '2-digit',
                        },
                      )}
                      {!notificacao.lida && ' · por ler (clique para marcar)'}
                    </time>
                  </span>
                </button>
              </li>
            ))}
          </ul>
        </div>
      )}
    </div>
  )
}
