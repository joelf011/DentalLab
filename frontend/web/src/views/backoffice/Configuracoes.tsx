import { useEffect, useState } from 'react'
import { ErroApi, pedido } from '../../api'
import { Erro, acao, campo, useFormulario } from '../../formularios'
import type { User } from '../../data'

const campos = {
  Laboratório: {
    nome: 'Nome',
    nif: 'NIF',
    morada: 'Morada',
    telefone: 'Telefone',
    email: 'Email',
    apresentacao: 'Apresentação',
  },
  Conta: { nome: 'Nome', email: 'Email' },
  Segurança: {
    password_atual: 'Palavra-passe atual',
    password_nova: 'Nova palavra-passe',
    confirmar: 'Confirmar nova palavra-passe',
  },
}
type Secao = keyof typeof campos
type Props = { user: User; onUser: (user: User) => void }
function Formulario({ secao, user, onUser }: Props & { secao: Secao }) {
  const [dados, setDados] = useState<Record<string, string>>(
    secao === 'Conta' ? { nome: user.name, email: user.email } : {},
  )
  const [base, setBase] = useState(dados)
  const [pronto, setPronto] = useState(secao !== 'Laboratório')
  const [tentativa, repetir] = useState(0)
  const [aviso, setAviso] = useState('')
  const { executar, erros, setErros, ocupado, falha } = useFormulario()
  useEffect(() => {
    if (secao !== 'Laboratório') return
    let atual = true
    pedido<Record<string, string | null>>('GET', '/laboratorio')
      .then((lab) => {
        if (!atual) return
        const valores = Object.fromEntries(
          Object.keys(campos.Laboratório).map((chave) => [
            chave,
            lab[chave] ?? '',
          ]),
        )
        setDados(valores)
        setBase(valores)
        setPronto(true)
        setErros({})
      })
      .catch((erro) => {
        if (atual)
          falha(
            erro instanceof ErroApi && erro.codigo === 404
              ? new Error(
                  'As configurações do laboratório aguardam a atualização do serviço.',
                )
              : erro,
          )
      })
    return () => {
      atual = false
    }
  }, [secao, tentativa, falha, setErros])
  function guardar() {
    setAviso('')
    const problemas: Record<string, string> = {}
    if (secao !== 'Segurança') {
      if (!dados.nome?.trim() || dados.nome.trim().length > 150)
        problemas.nome = 'Indique um nome até 150 caracteres.'
      if (
        (secao === 'Conta' || dados.email) &&
        !/^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$/.test(dados.email ?? '')
      )
        problemas.email = 'Indique um email válido.'
      if (dados.nif && !/^\d{9}$/.test(dados.nif))
        problemas.nif = 'Indique nove algarismos.'
    } else {
      if (!dados.password_atual)
        problemas.password_atual = 'Indique a palavra-passe atual.'
      if (
        !dados.password_nova ||
        dados.password_nova.length < 8 ||
        dados.password_nova.length > 72
      )
        problemas.password_nova = 'Use entre 8 e 72 caracteres.'
      if (dados.confirmar !== dados.password_nova)
        problemas.confirmar = 'As palavras-passe devem coincidir.'
    }
    if (Object.keys(problemas).length) {
      setErros(problemas)
      return
    }
    executar(async () => {
      if (secao === 'Segurança') {
        await pedido('PUT', '/conta/palavra-passe', {
          password_atual: dados.password_atual,
          password_nova: dados.password_nova,
        })
        setDados({})
      } else {
        const alterados = Object.fromEntries(
          Object.entries(dados)
            .filter(([chave, valor]) => valor !== base[chave])
            .map(([chave, valor]) => [chave, valor.trim()]),
        )
        if (!Object.keys(alterados).length) return
        await pedido(
          'PATCH',
          secao === 'Conta' ? '/utilizadores/' + user.id : '/laboratorio',
          alterados,
        )
        if (secao === 'Conta')
          onUser({
            ...user,
            name: dados.nome.trim(),
            email: dados.email.trim(),
          })
        setBase(dados)
      }
      setAviso('Alterações guardadas.')
    })
  }
  return (
    <form
      noValidate
      onSubmit={(event) => {
        event.preventDefault()
        guardar()
      }}
      className="space-y-4 max-w-xl"
    >
      <h2 className="text-xl font-serif">{secao}</h2>
      <Erro texto={erros.geral} />
      {!pronto && (
        <button
          type="button"
          className={acao}
          onClick={() => repetir((valor) => valor + 1)}
        >
          Voltar a carregar o laboratório
        </button>
      )}
      <fieldset disabled={!pronto || ocupado} className="space-y-4">
        {Object.entries(campos[secao]).map(([chave, label]) => (
          <label key={chave} className="block">
            {label}
            <input
              className={campo}
              type={
                secao === 'Segurança'
                  ? 'password'
                  : chave === 'email'
                    ? 'email'
                    : 'text'
              }
              value={dados[chave] ?? ''}
              onChange={(event) =>
                setDados({ ...dados, [chave]: event.target.value })
              }
            />
            <Erro texto={erros[chave]} />
          </label>
        ))}
        <button className={acao}>Guardar</button>
      </fieldset>
      <p role="status">{aviso}</p>
    </form>
  )
}
// A Conta do colaborador: o nome e o email só se veem (quem os muda é o Administrador);
// a palavra-passe muda-se aqui (PUT /conta/palavra-passe).
export function Conta(props: Props) {
  return (
    <div className="flex-1 overflow-y-auto p-7 space-y-6">
      <dl className="max-w-xl space-y-3">
        <div>
          <dt className="text-[10px] font-mono uppercase tracking-wider text-[var(--muted)]">
            Nome
          </dt>
          <dd className="text-[14px] text-[var(--ink)]">{props.user.name}</dd>
        </div>
        <div>
          <dt className="text-[10px] font-mono uppercase tracking-wider text-[var(--muted)]">
            Email
          </dt>
          <dd className="text-[14px] text-[var(--ink)]">{props.user.email}</dd>
        </div>
        <p className="text-[11px] text-[var(--muted)]">
          Para mudar o nome ou o email, fale com o Administrador.
        </p>
      </dl>
      <Formulario secao="Segurança" {...props} />
    </div>
  )
}

export default function Configuracoes(props: Props) {
  const [secao, setSecao] = useState<Secao>('Laboratório')
  return (
    <div className="flex-1 overflow-y-auto p-7 space-y-6">
      <h1 className="font-serif text-2xl">Configurações</h1>
      <nav className="flex gap-4">
        {(Object.keys(campos) as Secao[]).map((chave) => (
          <button
            key={chave}
            aria-pressed={chave === secao}
            className={chave === secao ? acao : 'px-4'}
            onClick={() => setSecao(chave)}
          >
            {chave}
          </button>
        ))}
      </nav>
      <Formulario key={secao} secao={secao} {...props} />
    </div>
  )
}
