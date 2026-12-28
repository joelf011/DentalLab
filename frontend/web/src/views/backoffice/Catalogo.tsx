import { useEffect, useState } from 'react'
import { pedido } from '../../api'
import { Erro, acao, campo, useFormulario } from '../../formularios'
import type { TipoTrabalhoApi } from '../../conversoes'
import { AppIcon } from '../../components/icons'

type Etapa = {
  id: number
  nome: string
  descricao: string | null
  ativa: boolean
}
type Item = TipoTrabalhoApi | Etapa
type Sequencia = { etapa_id: number; ordem: number }
const ativo = (item: Item) => ('ativa' in item ? item.ativa : item.ativo)

export default function Catalogo({ etapas }: { etapas: boolean }) {
  const rota = etapas ? '/etapas' : '/tipos-trabalho'
  const titulo = etapas ? 'Etapas de Produção' : 'Tipos de Trabalho'
  const [lista, setLista] = useState<Item[]>([])
  const [opcoes, setOpcoes] = useState<Etapa[]>([])
  const [id, setId] = useState<number | null>(null)
  const [nome, setNome] = useState('')
  const [descricao, setDescricao] = useState('')
  const [ordem, setOrdem] = useState<number[]>([])
  // Arrastar as etapas: a posição da que está a ser arrastada e a do sítio onde vai cair
  const [aArrastar, setAArrastar] = useState<number | null>(null)
  const [alvo, setAlvo] = useState<number | null>(null)
  const [aviso, setAviso] = useState('')
  const { erros, setErros, executar, ocupado, falha } = useFormulario()
  useEffect(() => {
    let atual = true
    Promise.all([
      pedido<Item[]>('GET', rota),
      etapas ? Promise.resolve([]) : pedido<Etapa[]>('GET', '/etapas'),
    ])
      .then(([itens, et]) => {
        if (atual) {
          setLista(itens)
          setOpcoes(et)
        }
      })
      .catch((erro) => {
        if (atual) falha(erro)
      })
    return () => {
      atual = false
    }
  }, [rota, etapas, falha])
  function abrir(item?: Item) {
    executar(async () => {
      const sequencia =
        item && !etapas
          ? await pedido<Sequencia[]>('GET', rota + '/' + item.id + '/etapas')
          : []
      setOrdem(
        sequencia
          .sort((a, b) => a.ordem - b.ordem)
          .map((etapa) => etapa.etapa_id),
      )
      setId(item?.id ?? 0)
      setNome(item?.nome ?? '')
      setDescricao(item?.descricao ?? '')
      setAviso('')
    })
  }
  // A linha dourada mostra onde a etapa vai cair: por cima da etapa de destino
  // quando sobe, por baixo quando desce (fica a seguir a ela)
  function linhaDoAlvo(indice: number) {
    const fina = 'border-b-[var(--line)]'
    if (aArrastar === null || alvo !== indice || aArrastar === indice)
      return `border-t-transparent ${fina}`
    return aArrastar > indice
      ? `border-t-[var(--gold)] ${fina}`
      : 'border-t-transparent border-b-[var(--gold)]'
  }
  function mover(indice: number, destino: number) {
    const nova = [...ordem]
    nova.splice(destino, 0, ...nova.splice(indice, 1))
    setOrdem(nova)
  }
  function guardar() {
    const problemas: Record<string, string> = {}
    if (!nome.trim() || nome.trim().length > 100)
      problemas.nome = 'Indique um nome com 1 a 100 caracteres.'
    if (
      !etapas &&
      (!ordem.length ||
        ordem.some(
          (id) => !opcoes.some((etapa) => etapa.id === id && etapa.ativa),
        ))
    ) {
      problemas.etapas = 'Escolha pelo menos uma etapa e remova as inativas.'
    }
    if (Object.keys(problemas).length) {
      setErros(problemas)
      return
    }
    executar(async () => {
      const dados = {
        nome: nome.trim(),
        descricao: descricao.trim(),
      }
      let alvo = id
      if (alvo) await pedido('PATCH', rota + '/' + alvo, dados)
      else {
        alvo = (await pedido<{ id: number }>('POST', rota, dados)).id
        setId(alvo)
      }
      if (!etapas)
        await pedido('PUT', rota + '/' + alvo + '/etapas', { etapas: ordem })
      setLista(await pedido<Item[]>('GET', rota))
      setId(null)
      setAviso('Alterações guardadas.')
    })
  }
  return (
    <div className="flex-1 overflow-y-auto p-4 md:p-7 space-y-5">
      <div className="flex justify-between items-center gap-3">
        <h1 className="font-serif text-2xl">{titulo}</h1>
        <button
          className={`${acao} whitespace-nowrap`}
          disabled={ocupado}
          onClick={() => abrir()}
        >
          {etapas ? 'Nova etapa' : 'Novo tipo'}
        </button>
      </div>
      <Erro texto={erros.geral} />
      {aviso && <p role="status">{aviso}</p>}
      {id !== null && (
        <fieldset
          disabled={ocupado}
          className="bg-white border border-[var(--line)] rounded-xl p-5 space-y-4"
        >
          <label className="block">
            Nome
            <input
              className={campo}
              value={nome}
              onChange={(event) => setNome(event.target.value)}
            />
            <Erro texto={erros.nome} />
          </label>
          <label className="block">
            Descrição
            <textarea
              className={campo}
              value={descricao}
              onChange={(event) => setDescricao(event.target.value)}
            />
            <Erro texto={erros.descricao} />
          </label>
          {!etapas && (
            <>
              <label className="block">
                Etapas de produção
                <select
                  className={campo}
                  value=""
                  onChange={(event) =>
                    setOrdem([...ordem, Number(event.target.value)])
                  }
                >
                  <option value="" disabled>
                    Adicionar etapa…
                  </option>
                  {opcoes
                    .filter((etapa) => etapa.ativa)
                    .map((etapa) => (
                      <option key={etapa.id} value={etapa.id}>
                        {etapa.nome}
                      </option>
                    ))}
                </select>
              </label>
              {/* As etapas mudam de lugar a arrastar (rato) ou com ↑ e ↓
                  (ecrãs táteis e teclado, onde o arrastar do navegador não funciona) */}
              <ol>
                {ordem.map((etapaId, indice) => (
                  <li
                    draggable
                    onDragStart={(event) => {
                      event.dataTransfer.effectAllowed = 'move'
                      event.dataTransfer.setData('text/plain', String(indice))
                      setAArrastar(indice)
                    }}
                    onDragOver={(event) => {
                      // sem isto, o navegador não deixa largar aqui
                      event.preventDefault()
                      setAlvo(indice)
                    }}
                    onDrop={(event) => {
                      event.preventDefault()
                      if (aArrastar !== null) mover(aArrastar, indice)
                      setAArrastar(null)
                      setAlvo(null)
                    }}
                    onDragEnd={() => {
                      setAArrastar(null)
                      setAlvo(null)
                    }}
                    className={`flex items-center gap-3 border-y-2 py-2 cursor-grab active:cursor-grabbing ${linhaDoAlvo(
                      indice,
                    )} ${aArrastar === indice ? 'opacity-50' : ''}`}
                    key={indice}
                  >
                    <AppIcon
                      name="grip"
                      className="h-4 w-4 text-[var(--muted)]"
                    />
                    <span className="flex-1">
                      {indice + 1}.{' '}
                      {opcoes.find((etapa) => etapa.id === etapaId)?.nome}
                    </span>
                    <button
                      disabled={!indice}
                      aria-label={'Subir etapa ' + (indice + 1)}
                      onClick={() => mover(indice, indice - 1)}
                      className="p-1 rounded hover:bg-[var(--soft)] disabled:opacity-30 cursor-pointer disabled:cursor-not-allowed"
                    >
                      <AppIcon name="arrow-up" className="h-3.5 w-3.5" />
                    </button>
                    <button
                      disabled={indice === ordem.length - 1}
                      aria-label={'Descer etapa ' + (indice + 1)}
                      onClick={() => mover(indice, indice + 1)}
                      className="p-1 rounded hover:bg-[var(--soft)] disabled:opacity-30 cursor-pointer disabled:cursor-not-allowed"
                    >
                      <AppIcon name="arrow-down" className="h-3.5 w-3.5" />
                    </button>
                    <button
                      onClick={() =>
                        setOrdem(
                          ordem.filter((_, posicao) => posicao !== indice),
                        )
                      }
                    >
                      Remover
                    </button>
                  </li>
                ))}
              </ol>
              <Erro texto={erros.etapas} />
            </>
          )}
          <div className="flex justify-end gap-4">
            <button
              onClick={() => {
                setId(null)
                setErros({})
              }}
            >
              Cancelar
            </button>
            <button className={acao} onClick={guardar}>
              Guardar
            </button>
          </div>
        </fieldset>
      )}
      <div className="bg-white border border-[var(--line)] rounded-xl divide-y divide-[var(--line)]">
        {lista.map((item) => (
          <div key={item.id} className="flex items-center gap-5 p-4 text-sm">
            <div className="flex-1">
              <strong>{item.nome}</strong>
              <p>{item.descricao}</p>
            </div>
            <span>{ativo(item) ? 'Ativo' : 'Inativo'}</span>
            <button disabled={ocupado} onClick={() => abrir(item)}>
              Editar
            </button>
            <button
              disabled={ocupado}
              onClick={() =>
                executar(async () => {
                  if (ativo(item)) await pedido('DELETE', rota + '/' + item.id)
                  else
                    await pedido('PATCH', rota + '/' + item.id, {
                      [etapas ? 'ativa' : 'ativo']: true,
                    })
                  setLista(await pedido<Item[]>('GET', rota))
                  setId(null)
                })
              }
            >
              {ativo(item) ? 'Desativar' : 'Reativar'}
            </button>
          </div>
        ))}
      </div>
    </div>
  )
}
