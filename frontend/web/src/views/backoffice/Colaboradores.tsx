import { useEffect, useState, type FormEvent } from 'react'
import { pedido } from '../../api'
import {
  paraPerfil,
  paraWorkOrder,
  type CargoApi,
  type TrabalhoApi,
  type UtilizadorApi,
} from '../../conversoes'
import {
  Avatar,
  Btn,
  COLAB_STATUS,
  ConfirmDialog,
  DeadlineBadge,
  ErrorState,
  Field,
  LoadingState,
  Modal,
  RoleBadge,
  SearchInput,
  SectionTitle,
  StatusBadge,
  useToast,
} from '../../components/ui'
import { AppIcon } from '../../components/icons'

// Página Colaboradores (só o Administrador): as pessoas do laboratório e a carga de cada uma.
// Ler: GET /utilizadores (as contas das clínicas ficam de fora: têm cliente_id).
// Criar: POST /utilizadores, com uma palavra-passe temporária (a pessoa muda-a no primeiro login).
// Editar, marcar como ausente e reativar: PATCH /utilizadores/:id. Desativar: DELETE /utilizadores/:id.
// A carga (etapas em curso, trabalhos por acabar, etapas concluídas no mês e a disponibilidade)
// vem da vista vw_carga_colaborador, junto com cada conta.

interface Props {
  onSelectWork: (id: string) => void
}

// O que cada cargo pode fazer (aparece no perfil e na janela de criar/editar)
const DESCRICAO_CARGO: Record<string, string> = {
  Administrador:
    'Acesso total: clientes, colaboradores, configurações e todos os trabalhos.',
  Colaborador:
    'Vê e assume trabalhos, executa etapas, adiciona notas e fotografias.',
}

// O ponto e o texto da disponibilidade de uma pessoa
function estadoDe(pessoa: UtilizadorApi) {
  if (!pessoa.ativo) return { label: 'Desativado', dot: 'bg-[var(--line)]' }
  if (pessoa.disponibilidade === 'Ausente') return COLAB_STATUS.ausente
  if (pessoa.disponibilidade === 'Ocupado') return COLAB_STATUS.ocupado
  return COLAB_STATUS.disponivel
}

export default function Colaboradores({ onSelectWork }: Props) {
  const [pessoas, setPessoas] = useState<UtilizadorApi[]>([])
  const [aCarregar, setACarregar] = useState(true)
  const [erro, setErro] = useState('')
  const [pesquisa, setPesquisa] = useState('')
  const [verDesativados, setVerDesativados] = useState(false)
  const [aCriar, setACriar] = useState(false)
  const [selecionadoId, setSelecionadoId] = useState<number | null>(null)

  // Pede as contas à API e fica só com as do laboratório
  function carregar() {
    pedido<UtilizadorApi[]>('GET', '/utilizadores')
      .then((contas) => {
        setPessoas(contas.filter((conta) => conta.cliente_id === null))
        setErro('')
      })
      .catch((falha: Error) => setErro(falha.message))
      .finally(() => setACarregar(false))
  }

  useEffect(() => {
    carregar()
  }, [])

  // A pessoa aberta vem sempre da lista: depois de uma alteração, a lista volta a ser pedida
  const selecionado = pessoas.find((pessoa) => pessoa.id === selecionadoId)
  if (selecionado) {
    return (
      <DetalheColaborador
        pessoa={selecionado}
        onVoltar={() => setSelecionadoId(null)}
        onAlterado={carregar}
        onSelectWork={onSelectWork}
      />
    )
  }

  const texto = pesquisa.trim().toLowerCase()
  const filtrados = pessoas.filter(
    (pessoa) =>
      (verDesativados || pessoa.ativo) &&
      (!texto ||
        pessoa.nome.toLowerCase().includes(texto) ||
        pessoa.email.toLowerCase().includes(texto) ||
        pessoa.cargo.toLowerCase().includes(texto)),
  )

  return (
    <div className="flex-1 flex flex-col overflow-hidden">
      {aCriar && (
        <JanelaColaborador
          onFechar={() => setACriar(false)}
          onGuardado={(id) => {
            setACriar(false)
            setSelecionadoId(id)
            carregar()
          }}
        />
      )}
      <div className="flex flex-wrap items-center gap-3 px-7 py-4 border-b border-[var(--line)] flex-shrink-0">
        <div className="flex-1 max-w-xs">
          <SearchInput
            value={pesquisa}
            onChange={setPesquisa}
            placeholder="Nome, email ou cargo..."
          />
        </div>
        <label className="flex items-center gap-2 text-[12px] text-[var(--muted)]">
          <input
            type="checkbox"
            checked={verDesativados}
            onChange={(e) => setVerDesativados(e.target.checked)}
          />
          Mostrar desativados
        </label>
        <div className="ml-auto">
          <Btn variant="primary" size="sm" onClick={() => setACriar(true)}>
            + Novo Colaborador
          </Btn>
        </div>
      </div>

      <div className="flex-1 overflow-y-auto p-7">
        {aCarregar && <LoadingState />}
        {!aCarregar && erro && <ErrorState message={erro} onRetry={carregar} />}
        {!aCarregar && !erro && filtrados.length === 0 && (
          <p className="text-[13px] text-[var(--muted)]">
            Não há colaboradores para mostrar.
          </p>
        )}
        <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
          {!erro &&
            filtrados.map((pessoa) => (
              <button
                key={pessoa.id}
                type="button"
                onClick={() => setSelecionadoId(pessoa.id)}
                className={`text-left bg-[var(--surface)] border border-[var(--line)] rounded-sm p-5 hover:border-[var(--gold)] transition-colors ${
                  pessoa.ativo ? '' : 'opacity-60'
                }`}
              >
                <div className="flex items-start justify-between mb-4">
                  <Avatar name={pessoa.nome} size="md" />
                  <RoleBadge role={paraPerfil(pessoa.cargo)} />
                </div>
                <h3 className="text-[14px] font-medium text-[var(--ink)]">
                  {pessoa.nome}
                </h3>
                <Disponibilidade pessoa={pessoa} />
                {pessoa.ativo && (
                  <div className="mt-4 pt-4 border-t border-[var(--line)] grid grid-cols-3 gap-2">
                    <Numero
                      titulo="Em curso"
                      valor={pessoa.etapas_em_curso}
                      destaque={(pessoa.etapas_em_curso ?? 0) > 2}
                    />
                    <Numero
                      titulo="Trabalhos"
                      valor={pessoa.trabalhos_por_acabar}
                    />
                    <Numero
                      titulo="Conc. mês"
                      valor={pessoa.etapas_concluidas_mes}
                    />
                  </div>
                )}
              </button>
            ))}
        </div>
      </div>
    </div>
  )
}

// O ponto colorido e o texto da disponibilidade
function Disponibilidade({ pessoa }: { pessoa: UtilizadorApi }) {
  const estado = estadoDe(pessoa)
  return (
    <div className="flex items-center gap-1.5 mt-2">
      <span className={`w-1.5 h-1.5 rounded-full ${estado.dot}`} />
      <span className="text-[11px] text-[var(--muted)] font-mono">
        {estado.label}
      </span>
    </div>
  )
}

// Um número da carga de trabalho (no cartão e no perfil)
function Numero({
  titulo,
  valor,
  destaque = false,
  grande = false,
}: {
  titulo: string
  valor: number | null
  destaque?: boolean
  grande?: boolean
}) {
  return (
    <div>
      <p className="text-[9px] font-mono text-[var(--muted)] uppercase tracking-wider">
        {titulo}
      </p>
      <p
        className={`font-serif mt-0.5 ${grande ? 'text-[36px] leading-none' : 'text-[22px]'} ${
          destaque ? 'text-[var(--gold-ink)]' : 'text-[var(--ink)]'
        }`}
      >
        {valor ?? 0}
      </p>
    </div>
  )
}

// ─── Detalhe de uma pessoa ────────────────────────────────────────────────────

function DetalheColaborador({
  pessoa,
  onVoltar,
  onAlterado,
  onSelectWork,
}: {
  pessoa: UtilizadorApi
  onVoltar: () => void
  onAlterado: () => void
  onSelectWork: (id: string) => void
}) {
  const [aEditar, setAEditar] = useState(false)
  const [confirmar, setConfirmar] = useState<
    'ausente' | 'desativar' | 'reativar' | null
  >(null)
  const [separador, setSeparador] = useState<'perfil' | 'trabalhos'>('perfil')
  const { show, ToastEl } = useToast()

  // Marca como ausente ou disponível, desativa ou reativa a conta.
  // Depois, a lista volta a ser pedida (a disponibilidade muda na vista da carga).
  async function executar() {
    const acao = confirmar
    setConfirmar(null)
    try {
      if (acao === 'ausente') {
        await pedido('PATCH', `/utilizadores/${pessoa.id}`, {
          ausente: !pessoa.ausente,
        })
        show(
          pessoa.ausente
            ? `${pessoa.nome} está novamente disponível.`
            : `${pessoa.nome} ficou ausente.`,
        )
      } else if (acao === 'desativar') {
        await pedido('DELETE', `/utilizadores/${pessoa.id}`)
        show(`A conta de ${pessoa.nome} foi desativada.`)
      } else if (acao === 'reativar') {
        await pedido('PATCH', `/utilizadores/${pessoa.id}`, { ativo: true })
        show(`A conta de ${pessoa.nome} foi reativada.`)
      }
      onAlterado()
    } catch (falha) {
      show((falha as Error).message, 'error')
    }
  }

  const porAcabar = pessoa.trabalhos_por_acabar ?? 0

  return (
    <div className="flex-1 flex flex-col overflow-hidden">
      {ToastEl}
      {aEditar && (
        <JanelaColaborador
          pessoa={pessoa}
          onFechar={() => setAEditar(false)}
          onGuardado={() => {
            setAEditar(false)
            show('Alterações guardadas.')
            onAlterado()
          }}
        />
      )}
      {confirmar === 'ausente' && (
        <ConfirmDialog
          title={pessoa.ausente ? 'Marcar disponível' : 'Marcar ausente'}
          message={
            pessoa.ausente
              ? 'A pessoa volta a poder receber etapas novas.'
              : 'A pessoa deixa de receber etapas novas. As etapas que já tem continuam atribuídas.'
          }
          onCancel={() => setConfirmar(null)}
          onConfirm={executar}
        />
      )}
      {confirmar === 'desativar' && (
        <ConfirmDialog
          title="Desativar conta"
          message={
            porAcabar > 0
              ? `Esta pessoa tem ${porAcabar} trabalho(s) com etapas por concluir, que continuam atribuídas. Reatribua-as antes de desativar. A conta deixa de poder entrar; o histórico fica guardado.`
              : 'A conta deixa de poder entrar e de aparecer nas atribuições. O histórico fica guardado.'
          }
          confirmLabel="Desativar"
          danger
          onCancel={() => setConfirmar(null)}
          onConfirm={executar}
        />
      )}
      {confirmar === 'reativar' && (
        <ConfirmDialog
          title="Reativar conta"
          message="A pessoa volta a poder entrar com a palavra-passe que tinha."
          onCancel={() => setConfirmar(null)}
          onConfirm={executar}
        />
      )}

      <div className="flex items-center gap-3 px-7 py-3 border-b border-[var(--line)] flex-shrink-0">
        <button
          type="button"
          onClick={onVoltar}
          className="text-[var(--muted)] hover:text-[var(--ink)] transition-colors flex items-center gap-1.5 text-[12px]"
        >
          <AppIcon name="arrow-left" className="h-3.5 w-3.5" />
          Colaboradores
        </button>
        <span className="text-[var(--muted)]">/</span>
        <span className="text-[12px] text-[var(--ink)]">{pessoa.nome}</span>
      </div>

      <div className="px-7 py-5 border-b border-[var(--line)] flex flex-wrap items-start gap-4 flex-shrink-0">
        <Avatar name={pessoa.nome} size="lg" />
        <div className="flex-1 min-w-[200px]">
          <div className="flex items-center gap-2 mb-1">
            <h1 className="text-[22px] font-serif text-[var(--ink)]">
              {pessoa.nome}
            </h1>
            <RoleBadge role={paraPerfil(pessoa.cargo)} />
          </div>
          <p className="text-[12px] text-[var(--muted)]">{pessoa.email}</p>
          <Disponibilidade pessoa={pessoa} />
        </div>
        <div className="flex flex-wrap items-center gap-2">
          {pessoa.ativo ? (
            <>
              <Btn size="sm" variant="ghost" onClick={() => setAEditar(true)}>
                Editar
              </Btn>
              <Btn
                size="sm"
                variant={pessoa.ausente ? 'primary' : 'secondary'}
                onClick={() => setConfirmar('ausente')}
              >
                {pessoa.ausente ? 'Marcar disponível' : 'Marcar ausente'}
              </Btn>
              <Btn
                size="sm"
                variant="danger"
                onClick={() => setConfirmar('desativar')}
              >
                Desativar conta
              </Btn>
            </>
          ) : (
            <Btn
              size="sm"
              variant="primary"
              onClick={() => setConfirmar('reativar')}
            >
              Reativar conta
            </Btn>
          )}
        </div>
      </div>

      <div className="flex items-center border-b border-[var(--line)] px-7 flex-shrink-0">
        {[
          { id: 'perfil' as const, label: 'Perfil' },
          { id: 'trabalhos' as const, label: `Trabalhos (${porAcabar})` },
        ].map((s) => (
          <button
            key={s.id}
            type="button"
            onClick={() => setSeparador(s.id)}
            className={`px-4 py-3 text-[12px] font-medium whitespace-nowrap border-b-2 transition-colors ${
              separador === s.id
                ? 'border-[var(--gold-ink)] text-[var(--gold-ink)]'
                : 'border-transparent text-[var(--muted)] hover:text-[var(--ink)]'
            }`}
          >
            {s.label}
          </button>
        ))}
      </div>

      <div className="flex-1 overflow-y-auto p-7">
        {separador === 'perfil' && (
          <div className="max-w-2xl grid grid-cols-1 md:grid-cols-2 gap-6">
            <div className="space-y-4">
              <SectionTitle>Dados da conta</SectionTitle>
              <Field label="Nome completo" value={pessoa.nome} />
              <Field label="E-mail" value={pessoa.email} />
              <Field
                label="Cargo"
                value={
                  <>
                    {pessoa.cargo}
                    <span className="block text-[11px] text-[var(--muted)] mt-0.5">
                      {DESCRICAO_CARGO[pessoa.cargo]}
                    </span>
                  </>
                }
              />
              <Field
                label="Membro desde"
                value={new Date(pessoa.criado_em).toLocaleDateString('pt-PT', {
                  year: 'numeric',
                  month: 'long',
                })}
              />
              {pessoa.password_temporaria && (
                <p className="text-[11px] text-[var(--gold-ink)]">
                  Ainda não mudou a palavra-passe temporária.
                </p>
              )}
            </div>
            {pessoa.ativo && (
              <div className="space-y-4">
                <SectionTitle>Carga de trabalho</SectionTitle>
                <div className="grid grid-cols-2 gap-4">
                  <Numero
                    titulo="Etapas em curso"
                    valor={pessoa.etapas_em_curso}
                    grande
                  />
                  <Numero
                    titulo="Trabalhos por acabar"
                    valor={pessoa.trabalhos_por_acabar}
                    grande
                  />
                  <Numero
                    titulo="Etapas concluídas este mês"
                    valor={pessoa.etapas_concluidas_mes}
                    grande
                  />
                </div>
              </div>
            )}
          </div>
        )}

        {separador === 'trabalhos' && (
          <TrabalhosDaPessoa pessoaId={pessoa.id} onSelectWork={onSelectWork} />
        )}
      </div>
    </div>
  )
}

// Os trabalhos em que a pessoa tem etapas por concluir (em curso ou só atribuídas).
// GET /trabalhos traz as etapas de cada trabalho, com o responsável de cada uma.
function TrabalhosDaPessoa({
  pessoaId,
  onSelectWork,
}: {
  pessoaId: number
  onSelectWork: (id: string) => void
}) {
  const [trabalhos, setTrabalhos] = useState<TrabalhoApi[] | null>(null)
  const [erro, setErro] = useState('')

  useEffect(() => {
    pedido<TrabalhoApi[]>('GET', '/trabalhos')
      .then(setTrabalhos)
      .catch((falha: Error) => setErro(falha.message))
  }, [])

  if (erro) return <ErrorState message={erro} />
  if (!trabalhos) return <LoadingState />

  // As etapas desta pessoa que ainda não acabaram
  const etapasPorAcabar = (trabalho: TrabalhoApi) =>
    trabalho.etapas.filter(
      (etapa) => etapa.responsavel_id === pessoaId && !etapa.data_conclusao,
    )
  const daPessoa = trabalhos.filter(
    (trabalho) => etapasPorAcabar(trabalho).length > 0,
  )

  if (daPessoa.length === 0) {
    return (
      <p className="text-[12px] text-[var(--muted)]">
        Sem etapas por concluir.
      </p>
    )
  }

  return (
    <div className="max-w-3xl space-y-1.5">
      {daPessoa.map((trabalho) => {
        const work = paraWorkOrder(trabalho)
        const etapas = etapasPorAcabar(trabalho)
          .map((etapa) =>
            etapa.data_inicio ? `${etapa.nome} (em curso)` : etapa.nome,
          )
          .join(', ')
        return (
          <button
            key={trabalho.id}
            type="button"
            onClick={() => onSelectWork(work.id)}
            className="w-full text-left flex flex-wrap items-center gap-3 px-4 py-3.5 bg-[var(--surface)] border border-[var(--line)] rounded-sm hover:border-[var(--gold)] transition-colors"
          >
            <span className="text-[11px] font-mono text-[var(--muted)] w-[120px] flex-shrink-0">
              {work.ref}
            </span>
            <div className="flex-1 min-w-[180px]">
              <p className="text-[12px] text-[var(--ink)] truncate">
                {work.tipoName} · {work.clienteName}
              </p>
              <p className="text-[11px] text-[var(--muted)] truncate">
                {etapas}
              </p>
            </div>
            {work.prazo && (
              <DeadlineBadge prazo={work.prazo} status={work.status} />
            )}
            <StatusBadge status={work.status} stage={work.etapaAtual} />
          </button>
        )
      })}
    </div>
  )
}

// ─── Janela de criar / editar ─────────────────────────────────────────────────

// Sem "pessoa": cria uma conta nova (POST). Com "pessoa": altera essa conta (PATCH, só o que mudou).
function JanelaColaborador({
  pessoa,
  onFechar,
  onGuardado,
}: {
  pessoa?: UtilizadorApi
  onFechar: () => void
  onGuardado: (id: number) => void
}) {
  const [cargos, setCargos] = useState<CargoApi[]>([])
  const [nome, setNome] = useState(pessoa?.nome ?? '')
  const [email, setEmail] = useState(pessoa?.email ?? '')
  const [cargoId, setCargoId] = useState(pessoa ? String(pessoa.cargo_id) : '')
  const [palavraPasse, setPalavraPasse] = useState('')
  const [erro, setErro] = useState('')
  const [aGuardar, setAGuardar] = useState(false)

  // Os cargos do laboratório (o cargo Cliente é só para as contas das clínicas)
  useEffect(() => {
    pedido<CargoApi[]>('GET', '/cargos')
      .then((lista) => {
        const doLaboratorio = lista.filter((c) => c.designacao !== 'Cliente')
        setCargos(doLaboratorio)
        // Numa conta nova, o cargo começa em "Colaborador"
        const colaborador = doLaboratorio.find(
          (c) => c.designacao === 'Colaborador',
        )
        if (colaborador) {
          setCargoId((atual) => atual || String(colaborador.id))
        }
      })
      .catch((falha: Error) => setErro(falha.message))
  }, [])

  async function guardar(evento: FormEvent) {
    evento.preventDefault()
    setErro('')
    setAGuardar(true)
    try {
      if (!pessoa) {
        const criado = await pedido<{ id: number }>('POST', '/utilizadores', {
          nome: nome.trim(),
          email: email.trim(),
          cargo_id: Number(cargoId),
          password: palavraPasse,
        })
        onGuardado(criado.id)
        return
      }
      // Só se enviam os campos que mudaram
      const alteracoes: Record<string, unknown> = {}
      if (nome.trim() !== pessoa.nome) alteracoes.nome = nome.trim()
      if (email.trim() !== pessoa.email) alteracoes.email = email.trim()
      if (Number(cargoId) !== pessoa.cargo_id) {
        alteracoes.cargo_id = Number(cargoId)
      }
      if (palavraPasse) alteracoes.password = palavraPasse
      if (Object.keys(alteracoes).length > 0) {
        await pedido('PATCH', `/utilizadores/${pessoa.id}`, alteracoes)
      }
      onGuardado(pessoa.id)
    } catch (falha) {
      setErro((falha as Error).message)
      setAGuardar(false)
    }
  }

  const cargoEscolhido = cargos.find((c) => String(c.id) === cargoId)
  const campo =
    'w-full min-h-11 px-3 py-2 rounded-lg border border-[var(--line)] bg-[var(--surface)] text-[var(--ink)] focus:outline-2 focus:outline-[var(--gold)]'

  return (
    <Modal
      title={pessoa ? 'Editar colaborador' : 'Novo colaborador'}
      onClose={onFechar}
    >
      <form onSubmit={guardar} className="p-5 space-y-4">
        <label className="block text-[12px] text-[var(--ink)]">
          <span className="block mb-2 font-medium">Nome completo *</span>
          <input
            autoFocus
            required
            maxLength={150}
            value={nome}
            onChange={(e) => setNome(e.target.value)}
            className={campo}
          />
        </label>
        <label className="block text-[12px] text-[var(--ink)]">
          <span className="block mb-2 font-medium">E-mail *</span>
          <input
            required
            type="email"
            maxLength={254}
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            className={campo}
          />
        </label>
        <label className="block text-[12px] text-[var(--ink)]">
          <span className="block mb-2 font-medium">Cargo *</span>
          <select
            required
            value={cargoId}
            onChange={(e) => setCargoId(e.target.value)}
            className={campo}
          >
            {cargos.map((c) => (
              <option key={c.id} value={c.id}>
                {c.designacao}
              </option>
            ))}
          </select>
          {cargoEscolhido && (
            <span className="block mt-1 text-[11px] text-[var(--muted)]">
              {DESCRICAO_CARGO[cargoEscolhido.designacao]}
            </span>
          )}
        </label>
        <label className="block text-[12px] text-[var(--ink)]">
          <span className="block mb-2 font-medium">
            {pessoa
              ? 'Nova palavra-passe temporária'
              : 'Palavra-passe temporária *'}
          </span>
          <input
            required={!pessoa}
            type="text"
            autoComplete="off"
            minLength={8}
            maxLength={72}
            value={palavraPasse}
            onChange={(e) => setPalavraPasse(e.target.value)}
            className={campo}
          />
          <span className="block mt-1 text-[11px] text-[var(--muted)]">
            {pessoa
              ? 'Deixe em branco para não mudar. Se escrever uma, a pessoa tem de a mudar no próximo login.'
              : 'Pelo menos 8 caracteres. Dê-a à pessoa: tem de a mudar no primeiro login.'}
          </span>
        </label>
        {erro && (
          <p role="alert" className="text-[12px] text-red-600">
            {erro}
          </p>
        )}
        <div className="flex justify-end gap-3 pt-2">
          <button
            type="button"
            onClick={onFechar}
            className="min-h-11 px-4 text-[var(--muted)]"
          >
            Cancelar
          </button>
          <button
            type="submit"
            disabled={aGuardar || cargos.length === 0}
            className="min-h-11 px-5 rounded-lg bg-[var(--gold)] text-[#181B20] font-semibold text-[13px] disabled:opacity-40"
          >
            {aGuardar
              ? 'A guardar...'
              : pessoa
                ? 'Guardar alterações'
                : 'Criar'}
          </button>
        </div>
      </form>
    </Modal>
  )
}
