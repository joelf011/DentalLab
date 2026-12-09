import { useEffect, useState } from 'react'
import { pedido } from '../../api'
import { Erro, acao, campo, useFormulario } from '../../formularios'
import type { TipoTrabalhoApi } from '../../conversoes'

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
  const [natureza, setNatureza] = useState('FISICO')
  const [ordem, setOrdem] = useState<number[]>([])
  const [aviso, setAviso] = useState('')
  const { erros, setErros, executar, ocupado, falha } = useFormulario()
  const suportaNatureza = lista.some((item) => 'natureza' in item)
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
      setNatureza(
        item && 'natureza' in item ? (item.natureza ?? 'FISICO') : 'FISICO',
      )
      setAviso('')
    })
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
        ...(!etapas && suportaNatureza ? { natureza } : {}),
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
    <div className="flex-1 overflow-y-auto p-7 space-y-5">
      <div className="flex justify-between items-center">
        <h1 className="font-serif text-2xl">{titulo}</h1>
        <button className={acao} disabled={ocupado} onClick={() => abrir()}>
          {etapas ? 'Nova etapa' : 'Novo tipo'}
        </button>
      </div>
      <Erro texto={erros.geral} />
      {aviso && <p role="status">{aviso}</p>}
      {!etapas && !suportaNatureza && (
        <p className="text-sm text-amber-800">
          A natureza do catálogo ficará disponível após a atualização do
          serviço.
        </p>
      )}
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
                Natureza
                <select
                  disabled={!suportaNatureza}
                  className={campo}
                  value={natureza}
                  onChange={(event) => setNatureza(event.target.value)}
                >
                  <option value="FISICO">Físico</option>
                  <option value="DIGITAL">Digital</option>
                </select>
                <Erro texto={erros.natureza} />
              </label>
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
              <ol>
                {ordem.map((etapaId, indice) => (
                  <li
                    className="flex items-center gap-4 border-b border-[var(--line)] py-2"
                    key={indice}
                  >
                    <span className="flex-1">
                      {indice + 1}.{' '}
                      {opcoes.find((etapa) => etapa.id === etapaId)?.nome}
                    </span>
                    <button
                      disabled={!indice}
                      aria-label={'Subir etapa ' + (indice + 1)}
                      onClick={() => mover(indice, indice - 1)}
                    >
                      ↑
                    </button>
                    <button
                      disabled={indice === ordem.length - 1}
                      aria-label={'Descer etapa ' + (indice + 1)}
                      onClick={() => mover(indice, indice + 1)}
                    >
                      ↓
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
            {'natureza' in item && (
              <span>{item.natureza === 'DIGITAL' ? 'Digital' : 'Físico'}</span>
            )}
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
