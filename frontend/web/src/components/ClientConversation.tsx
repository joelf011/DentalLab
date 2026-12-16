import { useEffect, useState } from 'react'
import { pedido } from '../api'
import type { ComentarioApi, FicheiroApi } from '../conversoes'
import { enviarAnexos, textoComAnexos } from '../anexos'
import { CartaoNota, FormularioNota } from './Notas'

// Conversa entre a clínica e o laboratório sobre uma encomenda.
// Usa-se dos dois lados: na aba "Notas" do detalhe da encomenda (clínica)
// e nas Notas do detalhe do trabalho (laboratório).
// As mensagens vêm da API (GET e POST /ordens/:id/comentarios);
// quando um lado escreve, o outro recebe uma notificação.
// Cada mensagem pode levar ficheiros: vão para a encomenda (POST /ordens/:id/ficheiros),
// e por isso aparecem também nos Ficheiros, dos dois lados. Ficam ligados à mensagem
// e apagam-se com ela (quem a escreveu, ou o Administrador, pode apagá-la).
//
// Exemplo: <ClientConversation ordemId={ordem.id} lado="clinica" />
// Uma mensagem da conversa, como o ecrã a mostra
interface Mensagem {
  id: number
  utilizadorId: number
  daClinica: boolean
  autor: string
  data: string
  conteudo: string
}

function paraMensagem(comentario: ComentarioApi): Mensagem {
  return {
    id: comentario.id,
    utilizadorId: comentario.utilizador_id,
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
  onTotal,
  quemSou,
}: {
  ordemId: number
  lado?: 'clinica' | 'laboratorio'
  // Depois de enviar ou apagar anexos (para quem mostra a lista de ficheiros a voltar a lê-la)
  onFicheirosMudaram?: () => void
  // Quantas mensagens há (para o separador mostrar o número)
  onTotal?: (total: number) => void
  // Quem está a ver: pode apagar as mensagens que escreveu (o Administrador, todas)
  quemSou?: { id: string; admin: boolean }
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
        onTotal?.(lista.length)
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
  }, [ordemId, versao, onTotal])

  // Primeiro os anexos (POST /ordens/:id/ficheiros), depois a mensagem com os nomes dos que foram.
  // Devolve os erros dos anexos que falharam (a mensagem vai na mesma).
  async function enviar(conteudo: string, anexos: File[]) {
    const { enviados, ids, erros } = await enviarAnexos(
      `/ordens/${ordemId}/ficheiros`,
      anexos,
    )
    const texto = textoComAnexos(conteudo, enviados)
    if (texto)
      await pedido<ComentarioApi>('POST', `/ordens/${ordemId}/comentarios`, {
        conteudo: texto,
        ficheiros: ids,
      })
    setVersao((v) => v + 1)
    if (enviados.length) onFicheirosMudaram?.()
    return erros
  }

  // Apaga uma mensagem e os seus anexos (DELETE /comentarios/:id)
  async function apagar(mensagem: Mensagem) {
    await pedido('DELETE', `/comentarios/${mensagem.id}`)
    setVersao((v) => v + 1)
    onFicheirosMudaram?.()
  }
  const podeApagar = (mensagem: Mensagem) =>
    Boolean(quemSou) &&
    (quemSou!.admin || String(mensagem.utilizadorId) === quemSou!.id)

  return (
    <Conversa
      id={`ordem-${ordemId}`}
      lado={lado}
      mensagens={mensagens}
      ficheiros={ficheiros}
      aCarregar={aCarregar}
      erroAoCarregar={erro}
      aoEnviar={enviar}
      aoApagar={(mensagem) =>
        podeApagar(mensagem) ? () => apagar(mensagem) : undefined
      }
    />
  )
}

// O aspeto da conversa: as mensagens e o formulário para escrever outra
// (o cartão e o formulário são os de components/Notas.tsx, iguais às notas internas)
function Conversa({
  id,
  lado,
  mensagens,
  ficheiros,
  aCarregar,
  erroAoCarregar,
  aoEnviar,
  aoApagar,
}: {
  id: string
  lado: 'clinica' | 'laboratorio'
  mensagens: Mensagem[]
  ficheiros: FicheiroApi[]
  aCarregar: boolean
  erroAoCarregar: string
  aoEnviar: (conteudo: string, anexos: File[]) => Promise<string[]>
  // Para cada mensagem: a função que a apaga, ou undefined se quem vê não a pode apagar
  aoApagar: (mensagem: Mensagem) => (() => Promise<void>) | undefined
}) {
  return (
    <section className="space-y-4 text-[var(--ink)]">
      {/* Do lado do laboratório, o separador já diz "Conversa com a clínica" */}
      {lado === 'clinica' ? (
        <div>
          <h2 className="text-[16px] font-bold">
            Comunicação com o laboratório
          </h2>
          <p className="text-[12px] text-[var(--muted)] mt-1">
            Envie informações ou pedidos de alteração relativos a esta
            encomenda.
          </p>
        </div>
      ) : (
        <p className="text-[12px] text-[var(--muted)]">
          Mensagens trocadas com a clínica sobre esta encomenda. A clínica vê
          tudo o que aqui escrever.
        </p>
      )}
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
            Ainda não existem mensagens. Pode iniciar a conversa abaixo.
          </p>
        )}
        {mensagens.map((mensagem) => (
          <CartaoNota
            key={mensagem.id}
            notaId={mensagem.id}
            onApagar={aoApagar(mensagem)}
            etiqueta={mensagem.daClinica ? 'Clínica' : 'Laboratório'}
            autor={mensagem.autor}
            data={mensagem.data}
            texto={mensagem.conteudo}
            ficheiros={ficheiros}
          />
        ))}
      </div>
      <FormularioNota
        id={`nota-${id}`}
        rotulo="Adicionar nota"
        placeholder={`Escreva a sua mensagem ${lado === 'clinica' ? 'ao laboratório' : 'à clínica'}…`}
        aviso="Visível para a clínica e para o laboratório. Os anexos aparecem também nos Ficheiros."
        sucesso={`Nota enviada ${lado === 'clinica' ? 'ao laboratório' : 'à clínica'}.`}
        onEnviar={aoEnviar}
      />
    </section>
  )
}
