import { useEffect, useState, type FormEvent } from 'react'
import { NOTES } from '../data'
import { addClientNote, useMockWorkState } from '../mockWorkStore'
import { pedido } from '../api'
import type { ComentarioApi } from '../conversoes'

// Conversa entre a clínica e o laboratório sobre uma encomenda (aba "Informação" do detalhe da encomenda).
// Com ordemId: as mensagens vêm da API (GET e POST /ordens/:id/comentarios);
// quando a clínica escreve, o laboratório recebe uma notificação, e ao contrário também.
// Sem ordemId: usa as notas de demonstração (workId e clinicId), como os outros dados de demonstração.
//
// Exemplo: <ClientConversation ordemId={ordem.id} />
export default function ClientConversation({
  ordemId,
  workId = '',
  clinicId = '',
}: {
  ordemId?: number
  workId?: string
  clinicId?: string
}) {
  if (ordemId === undefined) {
    return <ConversaDemonstracao workId={workId} clinicId={clinicId} />
  }
  return <ConversaApi ordemId={ordemId} />
}

// Uma mensagem da conversa, como o ecrã a mostra
interface Mensagem {
  id: string
  daClinica: boolean
  autor: string
  data: string
  conteudo: string
}

function paraMensagem(comentario: ComentarioApi): Mensagem {
  return {
    id: String(comentario.id),
    daClinica: comentario.da_clinica,
    autor: comentario.autor,
    data: comentario.data_criacao,
    conteudo: comentario.conteudo,
  }
}

// A conversa com a API
function ConversaApi({ ordemId }: { ordemId: number }) {
  const [mensagens, setMensagens] = useState<Mensagem[]>([])
  const [aCarregar, setACarregar] = useState(true)
  const [erro, setErro] = useState('')

  // Ao abrir: GET /ordens/:id/comentarios (as mais antigas primeiro)
  useEffect(() => {
    let ativo = true // false se o ecrã fechar antes da resposta chegar
    pedido<ComentarioApi[]>('GET', `/ordens/${ordemId}/comentarios`)
      .then((lista) => {
        if (ativo) setMensagens(lista.map(paraMensagem))
      })
      .catch((falha: Error) => {
        if (ativo) setErro(falha.message)
      })
      .finally(() => {
        if (ativo) setACarregar(false)
      })
    return () => {
      ativo = false
    }
  }, [ordemId])

  // POST /ordens/:id/comentarios: a API devolve a mensagem criada, que passa a aparecer no fim
  async function enviar(conteudo: string) {
    const criado = await pedido<ComentarioApi>(
      'POST',
      `/ordens/${ordemId}/comentarios`,
      { conteudo },
    )
    setMensagens((atuais) => [...atuais, paraMensagem(criado)])
  }

  return (
    <Conversa
      id={`ordem-${ordemId}`}
      mensagens={mensagens}
      aCarregar={aCarregar}
      erroAoCarregar={erro}
      aoEnviar={enviar}
    />
  )
}

// A conversa com as notas de demonstração
function ConversaDemonstracao({
  workId,
  clinicId,
}: {
  workId: string
  clinicId: string
}) {
  useMockWorkState()
  const mensagens = NOTES.filter(
    (n) => n.workId === workId && n.visibility === 'cliente',
  )
    .sort((a, b) => new Date(a.date).getTime() - new Date(b.date).getTime())
    .map((nota) => ({
      id: nota.id,
      daClinica: nota.authorRole === 'clinica',
      autor: nota.author,
      data: nota.date,
      conteudo: nota.content,
    }))

  async function enviar(conteudo: string) {
    addClientNote(workId, clinicId, conteudo)
  }

  return (
    <Conversa
      id={workId}
      mensagens={mensagens}
      aCarregar={false}
      erroAoCarregar=""
      aoEnviar={enviar}
    />
  )
}

// O aspeto da conversa: as mensagens e o formulário para escrever outra
function Conversa({
  id,
  mensagens,
  aCarregar,
  erroAoCarregar,
  aoEnviar,
}: {
  id: string
  mensagens: Mensagem[]
  aCarregar: boolean
  erroAoCarregar: string
  aoEnviar: (conteudo: string) => Promise<void>
}) {
  const [content, setContent] = useState('')
  const [error, setError] = useState('')
  const [sent, setSent] = useState(false)
  const [aEnviar, setAEnviar] = useState(false)

  async function submit(event: FormEvent) {
    event.preventDefault()
    setAEnviar(true)
    try {
      await aoEnviar(content.trim())
      setContent('')
      setError('')
      setSent(true)
    } catch (cause) {
      setError(
        cause instanceof Error
          ? cause.message
          : 'Não foi possível enviar a nota.',
      )
    } finally {
      setAEnviar(false)
    }
  }

  return (
    <section className="space-y-5 text-[var(--ink)]">
      <div>
        <h2 className="text-[16px] font-bold">Comunicação com o laboratório</h2>
        <p className="text-[12px] text-[var(--muted)] mt-1">
          Envie informações ou pedidos de alteração relativos a esta encomenda.
        </p>
      </div>
      <div className="space-y-3" aria-label="Notas partilhadas">
        {aCarregar && (
          <p className="text-[13px] text-[var(--muted)] py-3">
            A carregar as mensagens…
          </p>
        )}
        {erroAoCarregar && (
          <p role="alert" className="text-[13px] text-red-600 py-3">
            {erroAoCarregar}
          </p>
        )}
        {!aCarregar && !erroAoCarregar && !mensagens.length && (
          <p className="text-[13px] text-[var(--muted)] py-3">
            Ainda não existem notas. Pode iniciar a conversa abaixo.
          </p>
        )}
        {mensagens.map((mensagem) => (
          <article
            key={mensagem.id}
            className="rounded-xl border border-[var(--line)] bg-[var(--surface)] p-4 break-words"
          >
            <div className="flex flex-wrap items-center justify-between gap-2 mb-2 text-[11px]">
              <strong className="text-[var(--gold-ink)]">
                {mensagem.daClinica ? 'Clínica' : 'Laboratório'} ·{' '}
                {mensagem.autor}
              </strong>
              <time className="text-[var(--muted)]" dateTime={mensagem.data}>
                {new Date(mensagem.data).toLocaleString('pt-PT', {
                  day: '2-digit',
                  month: 'short',
                  hour: '2-digit',
                  minute: '2-digit',
                })}
              </time>
            </div>
            <p className="text-[13px] leading-relaxed whitespace-pre-wrap">
              {mensagem.conteudo}
            </p>
          </article>
        ))}
      </div>
      <form
        onSubmit={submit}
        className="rounded-xl border border-[var(--line)] bg-[var(--surface)] p-4 space-y-3"
      >
        <label
          className="block text-[13px] font-semibold"
          htmlFor={`note-${id}`}
        >
          Adicionar nota
        </label>
        <textarea
          id={`note-${id}`}
          required
          maxLength={5000}
          rows={4}
          value={content}
          onChange={(e) => {
            setContent(e.target.value)
            setSent(false)
            setError('')
          }}
          placeholder="Escreva a sua mensagem ao laboratório…"
          className="w-full min-w-0 min-h-28 resize-y rounded-lg border border-[var(--line)] bg-[var(--paper)] p-3 text-[13px] focus:outline-2 focus:outline-[var(--gold)]"
        />
        <p className="text-[11px] text-[var(--muted)]">
          Esta nota fica visível para a clínica e para o laboratório.
        </p>
        {error && (
          <p role="alert" className="text-[12px] text-red-600">
            {error}
          </p>
        )}
        {sent && (
          <p role="status" className="text-[12px] text-[var(--gold-ink)]">
            Nota enviada ao laboratório.
          </p>
        )}
        <button
          type="submit"
          disabled={!content.trim() || aEnviar}
          className="min-h-11 w-full sm:w-auto rounded-lg bg-[var(--gold)] px-5 py-3 text-[#181B20] text-[13px] font-bold disabled:opacity-40"
        >
          {aEnviar ? 'A enviar…' : 'Enviar nota'}
        </button>
      </form>
    </section>
  )
}
