import { useState } from 'react'
import { pedido } from '../api'
import { Erro, acao, campo, useFormulario } from '../formularios'
import CampoPalavraPasse from './CampoPalavraPasse'

// Os três campos: o nome que a API usa, o texto e o autocomplete do navegador
// (current-password: a que já tem; new-password: a nova, para o navegador não a preencher sozinho)
const CAMPOS = [
  ['password_atual', 'Palavra-passe atual', 'current-password'],
  ['password_nova', 'Nova palavra-passe', 'new-password'],
  ['confirmar', 'Confirmar nova palavra-passe', 'new-password'],
] as const

interface Props {
  titulo?: string // o título por cima dos campos (sem título, não aparece)
  aoMudar?: () => void // o que fazer depois de a palavra-passe mudar
}

// Mudar a palavra-passe de quem está ligado (PUT /conta/palavra-passe).
// Usado nas Configurações (Segurança), na Conta do colaborador e da clínica,
// e quando se entra com uma palavra-passe temporária.
export default function FormularioPalavraPasse({ titulo, aoMudar }: Props) {
  const [dados, setDados] = useState<Record<string, string>>({})
  const [aviso, setAviso] = useState('')
  const { executar, erros, setErros, ocupado } = useFormulario()

  function guardar() {
    setAviso('')
    // As mesmas regras da API: entre 8 e 72 caracteres e diferente da atual
    const problemas: Record<string, string> = {}
    if (!dados.password_atual)
      problemas.password_atual = 'Indique a palavra-passe atual.'
    if (
      !dados.password_nova ||
      dados.password_nova.length < 8 ||
      dados.password_nova.length > 72
    )
      problemas.password_nova = 'Use entre 8 e 72 caracteres.'
    else if (dados.password_nova === dados.password_atual)
      problemas.password_nova =
        'A nova palavra-passe tem de ser diferente da atual.'
    if (dados.confirmar !== dados.password_nova)
      problemas.confirmar = 'As palavras-passe devem coincidir.'
    if (Object.keys(problemas).length) {
      setErros(problemas)
      return
    }
    executar(async () => {
      await pedido('PUT', '/conta/palavra-passe', {
        password_atual: dados.password_atual,
        password_nova: dados.password_nova,
      })
      setDados({})
      setAviso('Palavra-passe alterada.')
      aoMudar?.()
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
      {titulo && <h2 className="text-xl font-serif">{titulo}</h2>}
      <Erro texto={erros.geral} />
      <fieldset disabled={ocupado} className="space-y-4">
        {CAMPOS.map(([chave, rotulo, autoComplete]) => (
          <div key={chave}>
            <label htmlFor={`palavra-passe-${chave}`} className="block">
              {rotulo}
            </label>
            <CampoPalavraPasse
              id={`palavra-passe-${chave}`}
              className={campo}
              autoComplete={autoComplete}
              maxLength={72}
              value={dados[chave] ?? ''}
              onChange={(event) =>
                setDados({ ...dados, [chave]: event.target.value })
              }
            />
            <Erro texto={erros[chave]} />
          </div>
        ))}
        <button className={acao}>Guardar</button>
      </fieldset>
      <p role="status">{aviso}</p>
    </form>
  )
}
