import { useState, type FormEvent } from 'react'
import type { FicheiroApi } from '../conversoes'
import { EscolherAnexos, TextoDaNota } from './Anexos'
import { AppIcon } from './icons'
import { ConfirmDialog } from './ui'

// As duas peças das notas, iguais em todo o lado (conversa com a clínica e notas internas):
// o cartão de uma nota e o formulário para escrever outra. Usam as cores do tema (modo claro e escuro).

// Uma nota: quem escreveu, quando, o texto e os anexos (links).
// Com onApagar (quem a escreveu, ou o Administrador), mostra o ícone "Apagar nota":
// depois de confirmar, a nota e os seus anexos são apagados (DELETE /comentarios/:id).
export function CartaoNota({
  notaId,
  autor,
  etiqueta,
  data,
  texto,
  ficheiros,
  onApagar,
}: {
  notaId: number
  autor: string
  etiqueta?: string // ex.: "Laboratório", "Clínica" ou "Transição · Acabamento"
  data: string
  texto: string
  ficheiros: FicheiroApi[]
  onApagar?: () => Promise<void>
}) {
  const [aConfirmar, setAConfirmar] = useState(false)
  const [erro, setErro] = useState('')
  const anexos = ficheiros.filter((f) => f.comentario_id === notaId)

  async function apagar() {
    setAConfirmar(false)
    setErro('')
    try {
      await onApagar?.()
    } catch (causa) {
      setErro(
        causa instanceof Error ? causa.message : 'Não foi possível apagar.',
      )
    }
  }

  return (
    <article className="rounded-xl border border-[var(--line)] bg-[var(--surface)] p-4 break-words">
      {aConfirmar && (
        <ConfirmDialog
          title="Apagar nota"
          message={`A nota deixa de estar disponível para todos${
            anexos.length
              ? `, e os anexos também: ${anexos.map((f) => f.nome).join(', ')}`
              : ''
          }. Esta ação não se pode desfazer.`}
          confirmLabel="Apagar"
          danger
          onCancel={() => setAConfirmar(false)}
          onConfirm={() => void apagar()}
        />
      )}
      <div className="flex flex-wrap items-center justify-between gap-2 mb-2 text-[11px]">
        <strong className="text-[var(--gold-ink)]">
          {etiqueta ? `${etiqueta} · ` : ''}
          {autor}
        </strong>
        <div className="flex items-center gap-1">
          <time className="text-[var(--muted)]" dateTime={data}>
            {new Date(data).toLocaleString('pt-PT', {
              day: '2-digit',
              month: 'short',
              hour: '2-digit',
              minute: '2-digit',
            })}
          </time>
          {onApagar && (
            <button
              type="button"
              aria-label="Apagar nota"
              title={anexos.length ? 'Apagar nota e anexos' : 'Apagar nota'}
              onClick={() => setAConfirmar(true)}
              className="inline-flex h-7 w-7 items-center justify-center rounded-md text-[var(--muted)] hover:bg-[var(--paper)] hover:text-red-700 focus-visible:outline-2 focus-visible:outline-[var(--gold)]"
            >
              <AppIcon name="trash" className="h-3.5 w-3.5" />
            </button>
          )}
        </div>
      </div>
      <div className="text-[var(--ink)]">
        <TextoDaNota texto={texto} ficheiros={ficheiros} notaId={notaId} />
      </div>
      {erro && (
        <p role="alert" className="mt-2 text-[12px] text-red-600">
          {erro}
        </p>
      )}
    </article>
  )
}

// Escrever uma nota (texto e/ou anexos). onEnviar devolve os erros dos anexos que falharam.
export function FormularioNota({
  id,
  rotulo,
  placeholder,
  aviso,
  sucesso,
  onEnviar,
}: {
  id: string
  rotulo: string
  placeholder: string
  aviso: string // quem vê a nota
  sucesso: string // mensagem depois de enviar
  onEnviar: (texto: string, anexos: File[]) => Promise<string[]>
}) {
  const [texto, setTexto] = useState('')
  const [anexos, setAnexos] = useState<File[]>([])
  const [erro, setErro] = useState('')
  const [enviado, setEnviado] = useState(false)
  const [aEnviar, setAEnviar] = useState(false)
  const vazio = !texto.trim() && !anexos.length

  async function submit(event: FormEvent) {
    event.preventDefault()
    if (vazio || aEnviar) return
    setAEnviar(true)
    setErro('')
    try {
      const erros = await onEnviar(texto.trim(), anexos)
      setTexto('')
      setAnexos([])
      setErro(erros.join(' '))
      setEnviado(true)
    } catch (causa) {
      setErro(
        causa instanceof Error ? causa.message : 'Não foi possível enviar.',
      )
    } finally {
      setAEnviar(false)
    }
  }

  return (
    <form
      onSubmit={submit}
      className="rounded-xl border border-[var(--line)] bg-[var(--surface)] p-4 space-y-3"
    >
      <label
        className="block text-[13px] font-semibold text-[var(--ink)]"
        htmlFor={id}
      >
        {rotulo}
      </label>
      <textarea
        id={id}
        maxLength={5000}
        rows={3}
        value={texto}
        onChange={(e) => {
          setTexto(e.target.value)
          setEnviado(false)
          setErro('')
        }}
        placeholder={placeholder}
        className="w-full min-w-0 resize-y rounded-lg border border-[var(--line)] bg-[var(--paper)] p-3 text-[13px] text-[var(--ink)] focus:outline-2 focus:outline-[var(--gold)]"
      />
      <EscolherAnexos
        anexos={anexos}
        onChange={(lista) => {
          setAnexos(lista)
          setEnviado(false)
        }}
        onErro={setErro}
        disabled={aEnviar}
      />
      <div className="flex flex-wrap items-center justify-between gap-3">
        <p className="text-[11px] text-[var(--muted)]">{aviso}</p>
        <button
          type="submit"
          disabled={vazio || aEnviar}
          className="min-h-10 rounded-lg bg-[var(--gold)] px-5 text-[#181B20] text-[13px] font-bold disabled:opacity-40"
        >
          {aEnviar ? 'A enviar…' : 'Enviar nota'}
        </button>
      </div>
      {erro && (
        <p role="alert" className="text-[12px] text-red-600">
          {erro}
        </p>
      )}
      {enviado && !erro && (
        <p role="status" className="text-[12px] text-[var(--gold-ink)]">
          {sucesso}
        </p>
      )}
    </form>
  )
}
