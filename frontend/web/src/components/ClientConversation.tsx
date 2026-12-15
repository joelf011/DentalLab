import { useEffect, useState, type FormEvent } from 'react'
import { pedido } from '../api'
import type { ComentarioApi, FicheiroApi } from '../conversoes'
import { enviarAnexos, textoComAnexos } from '../anexos'
import { EscolherAnexos, TextoDaNota } from './Anexos'

// Conversa entre a clínica e o laboratório sobre uma encomenda.
// Usa-se dos dois lados: na aba "Informação" do detalhe da encomenda (clínica)
// e nas Notas do detalhe do trabalho (laboratório).
// As mensagens vêm da API (GET e POST /ordens/:id/comentarios);
// quando um lado escreve, o outro recebe uma notificação.
// Cada mensagem pode levar ficheiros: vão para a encomenda (POST /ordens/:id/ficheiros),
// e por isso aparecem também nos Ficheiros, dos dois lados.
//
// Exemplo: <ClientConversation ordemId={ordem.id} lado="clinica" />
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

export default function ClientConversation({
  ordemId,
  lado = 'clinica',
  onFicheirosMudaram,
}: {
  ordemId: number
  lado?: 'clinica' | 'laboratorio'
  // Depois de enviar anexos (para quem mostra a lista de ficheiros a voltar a lê-la)
  onFicheirosMudaram?: () => void
}) {
  const [mensagens, setMensagens] = useState<Mensagem[]>([])
  const [ficheiros, setFicheiros] = useState<FicheiroApi[]>([])
  const [aCarregar, setACarregar] = useState(true)
  const [erro, setErro] = useState('')
  const [versao, setVersao] = useState(0)

  // Ao abrir: GET /ordens/:id/comentarios (as mais antigas primeiro) e os ficheiros da encomenda,
  // para os anexos das mensagens serem links
  useEffect(() => {
    let ativo = true // false se o ecrã fechar antes da resposta chegar
    Promise.all([
      pedido<ComentarioApi[]>('GET', `/ordens/${ordemId}/comentarios`),
      pedido<FicheiroApi[]>('GET', `/ordens/${ordemId}/ficheiros`).catch(
        () => [],
      ),
    ])
      .then(([lista, anexos]) => {
        if (!ativo) return
        setMensagens(lista.map(paraMensagem))
        setFicheiros(anexos)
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
  }, [ordemId, versao])

  // Primeiro os anexos (POST /ordens/:id/ficheiros), depois a mensagem com os nomes dos que foram.
  // Devolve os erros dos anexos que falharam (a mensagem vai na mesma).
  async function enviar(conteudo: string, anexos: File[]) {
    const { enviados, erros } = await enviarAnexos(
      `/ordens/${ordemId}/ficheiros`,
      anexos,
    )
    const texto = textoComAnexos(conteudo, enviados)
    if (texto)
      await pedido<ComentarioApi>('POST', `/ordens/${ordemId}/comentarios`, {
        conteudo: texto,
      })
    setVersao((v) => v + 1)
    if (enviados.length) onFicheirosMudaram?.()
    return erros
  }

  return (
    <Conversa
      id={`ordem-${ordemId}`}
      lado={lado}
      mensagens={mensagens}
      ficheiros={ficheiros}
      aCarregar={aCarregar}
      erroAoCarregar={erro}
      aoEnviar={enviar}
    />
  )
}

// O aspeto da conversa: as mensagens e o formulário para escrever outra
function Conversa({
  id,
  lado,
  mensagens,
  ficheiros,
  aCarregar,
  erroAoCarregar,
  aoEnviar,
}: {
  id: string
  lado: 'clinica' | 'laboratorio'
  mensagens: Mensagem[]
  ficheiros: FicheiroApi[]
  aCarregar: boolean
  erroAoCarregar: string
  aoEnviar: (conteudo: string, anexos: File[]) => Promise<string[]>
}) {
  const [content, setContent] = useState('')
  const [anexos, setAnexos] = useState<File[]>([])
  const [error, setError] = useState('')
  const [sent, setSent] = useState(false)
  const [aEnviar, setAEnviar] = useState(false)
  const outroLado = lado === 'clinica' ? 'laboratório' : 'clínica'

  async function submit(event: FormEvent) {
    event.preventDefault()
    if ((!content.trim() && !anexos.length) || aEnviar) return
    setAEnviar(true)
    setError('')
    try {
      const erros = await aoEnviar(content.trim(), anexos)
      setContent('')
      setAnexos([])
      setError(erros.join(' '))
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
        <h2 className="text-[16px] font-bold">
          {lado === 'clinica'
            ? 'Comunicação com o laboratório'
            : 'Conversa com a clínica'}
        </h2>
        <p className="text-[12px] text-[var(--muted)] mt-1">
          {lado === 'clinica'
            ? 'Envie informações ou pedidos de alteração relativos a esta encomenda.'
            : 'Mensagens trocadas com a clínica sobre esta encomenda. A clínica vê tudo o que aqui escrever.'}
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
            <TextoDaNota texto={mensagem.conteudo} ficheiros={ficheiros} />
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
          maxLength={5000}
          rows={4}
          value={content}
          onChange={(e) => {
            setContent(e.target.value)
            setSent(false)
            setError('')
          }}
          placeholder={`Escreva a sua mensagem ${lado === 'clinica' ? 'ao laboratório' : 'à clínica'}…`}
          className="w-full min-w-0 min-h-28 resize-y rounded-lg border border-[var(--line)] bg-[var(--paper)] p-3 text-[13px] focus:outline-2 focus:outline-[var(--gold)]"
        />
        <EscolherAnexos
          anexos={anexos}
          onChange={(lista) => {
            setAnexos(lista)
            setSent(false)
          }}
          onErro={setError}
          disabled={aEnviar}
        />
        <p className="text-[11px] text-[var(--muted)]">
          Esta nota e os anexos ficam visíveis para a clínica e para o
          laboratório. Os anexos aparecem também nos Ficheiros.
        </p>
        {error && (
          <p role="alert" className="text-[12px] text-red-600">
            {error}
          </p>
        )}
        {sent && !error && (
          <p role="status" className="text-[12px] text-[var(--gold-ink)]">
            Nota enviada {lado === 'clinica' ? 'ao' : 'à'} {outroLado}.
          </p>
        )}
        <button
          type="submit"
          disabled={(!content.trim() && !anexos.length) || aEnviar}
          className="min-h-11 w-full sm:w-auto rounded-lg bg-[var(--gold)] px-5 py-3 text-[#181B20] text-[13px] font-bold disabled:opacity-40"
        >
          {aEnviar ? 'A enviar…' : 'Enviar nota'}
        </button>
      </form>
    </section>
  )
}
