import { Fragment, useEffect, useState } from 'react'
import { pedido } from '../../api'
import {
  paraPerfil,
  type AtividadeApi,
  type PaginaAtividadesApi,
  type UtilizadorApi,
} from '../../conversoes'
import {
  Avatar,
  ErrorState,
  LoadingState,
  Pagination,
  RoleBadge,
  SearchInput,
} from '../../components/ui'
import { AppIcon } from '../../components/icons'

// Registo de Atividades (só o Administrador): quem alterou o quê e quando.
// As linhas são escritas sozinhas pelo trigger da BD (fn_trg_auditoria) em cada alteração;
// o site só as lê: GET /auditoria, com os filtros e as páginas feitos pela API.
// GET /utilizadores dá a lista de autores para o filtro.

// Linhas por página
const TAMANHO = 50

// Os tipos de ação (o filtro "Ação"); "Estado" = a ordem mudou de estado ou uma etapa começou/acabou
const TIPOS_ACAO = [
  'Criação',
  'Atualização',
  'Eliminação',
  'Estado',
  'Reabertura',
]

// As tabelas com registo, com o nome que se mostra no ecrã (o filtro "Área")
const AREAS: Record<string, string> = {
  ordem_trabalho: 'Ordem',
  trabalho: 'Trabalho',
  etapa_trabalho: 'Etapa',
  ficheiro: 'Ficheiro',
  cliente: 'Cliente',
  alteracao_cliente: 'Pedido de alteração',
  utilizador: 'Utilizador',
  tipo_trabalho: 'Tipo de trabalho',
  estado_ordem: 'Estado da ordem',
  cargo: 'Cargo',
  laboratorio: 'Laboratório',
}

export default function AuditLogs() {
  const [pesquisa, setPesquisa] = useState('')
  const [autorId, setAutorId] = useState('')
  const [tipoAcao, setTipoAcao] = useState('')
  const [area, setArea] = useState('')
  const [de, setDe] = useState('')
  const [ate, setAte] = useState('')
  const [pagina, setPagina] = useState(1)

  const [resultado, setResultado] = useState<PaginaAtividadesApi | null>(null)
  // Os filtros (em texto) do último resultado que chegou da API
  const [filtrosDoResultado, setFiltrosDoResultado] = useState('')
  const [erro, setErro] = useState('')
  const [autores, setAutores] = useState<UtilizadorApi[]>([])
  const [abertaId, setAbertaId] = useState<number | null>(null)
  // Muda a cada "Tentar novamente", para voltar a pedir a mesma página
  const [tentativa, setTentativa] = useState(0)

  // Os autores do filtro: todas as contas (também as das clínicas)
  useEffect(() => {
    pedido<UtilizadorApi[]>('GET', '/utilizadores')
      .then(setAutores)
      .catch(() => setAutores([]))
  }, [])

  // Os filtros e a página, como vão no endereço do pedido
  const parametros = new URLSearchParams({
    pagina: String(pagina),
    tamanho: String(TAMANHO),
  })
  if (pesquisa.trim()) parametros.set('pesquisa', pesquisa.trim())
  if (autorId) parametros.set('utilizador_id', autorId)
  if (tipoAcao) parametros.set('tipo_acao', tipoAcao)
  if (area) parametros.set('entidade', area)
  if (de) parametros.set('de', de)
  if (ate) parametros.set('ate', ate)
  const filtros = parametros.toString()

  // Os filtros mudaram e o resultado novo ainda não chegou
  const aFiltrar = resultado !== null && filtrosDoResultado !== filtros

  // Pede a página à API sempre que um filtro ou a página mudam.
  // Espera 400 ms antes de pedir: assim, ao escrever na pesquisa, não vai um pedido por cada letra.
  useEffect(() => {
    const espera = setTimeout(() => {
      pedido<PaginaAtividadesApi>('GET', `/auditoria?${filtros}`)
        .then((pag) => {
          setResultado(pag)
          setFiltrosDoResultado(filtros)
          setErro('')
        })
        .catch((falha: Error) => setErro(falha.message))
    }, 400)
    return () => clearTimeout(espera)
  }, [filtros, tentativa])

  // Um filtro novo começa sempre na primeira página
  function filtrar(mudar: (valor: string) => void) {
    return (valor: string) => {
      mudar(valor)
      setPagina(1)
    }
  }

  function limparFiltros() {
    setPesquisa('')
    setAutorId('')
    setTipoAcao('')
    setArea('')
    setDe('')
    setAte('')
    setPagina(1)
  }

  return (
    <div className="flex-1 flex flex-col overflow-hidden">
      <div className="flex-shrink-0 border-b border-[var(--line)] bg-[var(--surface)] px-7 py-5">
        <div className="flex items-end gap-3 flex-wrap">
          <div className="w-48">
            <SearchInput
              value={pesquisa}
              onChange={filtrar(setPesquisa)}
              placeholder="Autor ou descrição..."
            />
          </div>
          <Filtro label="Autor" value={autorId} onChange={filtrar(setAutorId)}>
            <option value="">Todos</option>
            {autores.map((autor) => (
              <option key={autor.id} value={autor.id}>
                {autor.nome}
                {autor.cliente ? ` (${autor.cliente})` : ''}
              </option>
            ))}
          </Filtro>
          <Filtro label="Ação" value={tipoAcao} onChange={filtrar(setTipoAcao)}>
            <option value="">Todas</option>
            {TIPOS_ACAO.map((tipo) => (
              <option key={tipo}>{tipo}</option>
            ))}
          </Filtro>
          <Filtro label="Área" value={area} onChange={filtrar(setArea)}>
            <option value="">Todas</option>
            {Object.entries(AREAS).map(([tabela, nome]) => (
              <option key={tabela} value={tabela}>
                {nome}
              </option>
            ))}
          </Filtro>
          <Data label="De" value={de} onChange={filtrar(setDe)} />
          <Data label="Até" value={ate} onChange={filtrar(setAte)} />
          <button
            type="button"
            onClick={limparFiltros}
            className="px-3 py-2 text-[11px] text-[var(--muted)] hover:text-[var(--ink)] cursor-pointer"
          >
            Limpar filtros
          </button>
          {/* Enquanto espera pela API, "A filtrar…"; depois, quantos registos há */}
          {aFiltrar ? (
            <span className="ml-auto inline-flex items-center gap-1.5 py-2 text-[11px] text-[var(--muted)]">
              <AppIcon name="loader" className="h-3.5 w-3.5 animate-spin" />
              <span>A filtrar…</span>
            </span>
          ) : (
            resultado && (
              <span className="ml-auto py-2 text-[11px] font-mono text-[var(--muted)]">
                {resultado.total} registo{resultado.total !== 1 ? 's' : ''}
              </span>
            )
          )}
        </div>
      </div>

      <div className="flex-1 overflow-auto bg-[var(--surface)]">
        {erro && (
          <ErrorState
            message={erro}
            onRetry={() => setTentativa((n) => n + 1)}
          />
        )}
        {!erro && !resultado && <LoadingState />}
        {!erro && resultado && (
          <div
            className={`min-w-[1050px] transition-opacity ${aFiltrar ? 'opacity-50' : ''}`}
          >
            <div className="grid grid-cols-[150px_210px_110px_150px_minmax(300px,1fr)] gap-4 px-7 py-3 border-b border-[var(--line)] bg-[var(--soft)] sticky top-0">
              {['Data e hora', 'Autor', 'Ação', 'Área', 'Descrição'].map(
                (titulo) => (
                  <span
                    key={titulo}
                    className="text-[9px] font-mono text-[var(--muted)] uppercase tracking-wider"
                  >
                    {titulo}
                  </span>
                ),
              )}
            </div>
            {resultado.itens.map((linha) => (
              <Fragment key={linha.id}>
                <button
                  type="button"
                  onClick={() =>
                    setAbertaId(abertaId === linha.id ? null : linha.id)
                  }
                  aria-expanded={abertaId === linha.id}
                  title="Ver os valores alterados"
                  className="w-full text-left grid grid-cols-[150px_210px_110px_150px_minmax(300px,1fr)] gap-4 items-center px-7 py-4 border-b border-[var(--line)] hover:bg-[var(--soft)]"
                >
                  <span className="text-[11px] font-mono text-[var(--muted)]">
                    {new Date(linha.data_hora).toLocaleString('pt-PT')}
                  </span>
                  <span className="flex items-center gap-2.5">
                    <Avatar name={linha.autor ?? '?'} size="sm" />
                    <span>
                      <span className="block text-[12px] text-[var(--ink)]">
                        {linha.autor ?? 'Sem sessão'}
                      </span>
                      {linha.cargo_autor && (
                        <span className="block mt-1">
                          <RoleBadge role={paraPerfil(linha.cargo_autor)} />
                        </span>
                      )}
                    </span>
                  </span>
                  <span className="text-[10px] font-mono text-[var(--muted)]">
                    {linha.tipo_acao}
                  </span>
                  <span className="text-[11px] font-mono font-semibold text-[var(--gold-ink)]">
                    {AREAS[linha.entidade_afetada] ?? linha.entidade_afetada}
                    {linha.id_entidade_afetada !== null &&
                      ` n.º ${linha.id_entidade_afetada}`}
                  </span>
                  <span className="text-[12px] text-[var(--ink)] leading-relaxed">
                    {linha.descricao}
                  </span>
                </button>
                {abertaId === linha.id && <ValoresAlterados linha={linha} />}
              </Fragment>
            ))}
            {resultado.itens.length === 0 && (
              <div className="py-20 text-center text-[13px] text-[var(--muted)]">
                Sem registos para os filtros selecionados.
              </div>
            )}
            <Pagination
              page={pagina}
              total={resultado.total}
              perPage={TAMANHO}
              onChange={setPagina}
            />
          </div>
        )}
      </div>
    </div>
  )
}

// Os campos que a alteração mudou: o valor de antes e o de depois.
// Numa criação só há "depois"; numa eliminação, só "antes".
function ValoresAlterados({ linha }: { linha: AtividadeApi }) {
  const antes = linha.valores_anteriores ?? {}
  const depois = linha.valores_posteriores ?? {}
  const campos = [
    ...new Set([...Object.keys(antes), ...Object.keys(depois)]),
  ].filter(
    (campo) => JSON.stringify(antes[campo]) !== JSON.stringify(depois[campo]),
  )

  return (
    <div className="px-7 py-4 border-b border-[var(--line)] bg-[var(--soft)]">
      {campos.length === 0 ? (
        <p className="text-[12px] text-[var(--muted)]">
          Nenhum campo mudou de valor.
        </p>
      ) : (
        <table className="text-[11px] font-mono">
          <thead>
            <tr className="text-left text-[var(--muted)]">
              <th className="pr-6 pb-1 font-normal">Campo</th>
              {linha.valores_anteriores && (
                <th className="pr-6 pb-1 font-normal">Antes</th>
              )}
              {linha.valores_posteriores && (
                <th className="pb-1 font-normal">Depois</th>
              )}
            </tr>
          </thead>
          <tbody>
            {campos.map((campo) => (
              <tr key={campo} className="align-top text-[var(--ink)]">
                <td className="pr-6 py-0.5 text-[var(--muted)]">{campo}</td>
                {linha.valores_anteriores && (
                  <td className="pr-6 py-0.5 break-all">
                    {mostrarValor(antes[campo])}
                  </td>
                )}
                {linha.valores_posteriores && (
                  <td className="py-0.5 break-all">
                    {mostrarValor(depois[campo])}
                  </td>
                )}
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </div>
  )
}

// Um valor guardado no registo, em texto (vazio = —)
function mostrarValor(valor: unknown) {
  if (valor === null || valor === undefined || valor === '') return '—'
  if (typeof valor === 'object') return JSON.stringify(valor)
  return String(valor)
}

function Filtro({
  label,
  value,
  onChange,
  children,
}: {
  label: string
  value: string
  onChange: (value: string) => void
  children: React.ReactNode
}) {
  return (
    <label className="space-y-1">
      <span className="block text-[9px] font-mono text-[var(--muted)] uppercase">
        {label}
      </span>
      <select
        value={value}
        onChange={(event) => onChange(event.target.value)}
        className="h-9 max-w-[180px] rounded-md border border-[var(--input-line)] bg-[var(--surface)] px-3 text-[11px] text-[var(--ink)] focus:border-[var(--gold-ink)] focus:outline-none"
      >
        {children}
      </select>
    </label>
  )
}

function Data({
  label,
  value,
  onChange,
}: {
  label: string
  value: string
  onChange: (value: string) => void
}) {
  return (
    <label className="space-y-1">
      <span className="block text-[9px] font-mono text-[var(--muted)] uppercase">
        {label}
      </span>
      <input
        type="date"
        value={value}
        onChange={(event) => onChange(event.target.value)}
        className="h-9 rounded-md border border-[var(--input-line)] bg-[var(--surface)] px-3 text-[11px] text-[var(--ink)] focus:border-[var(--gold-ink)] focus:outline-none"
      />
    </label>
  )
}
