import { useState } from 'react'
import BrandLogo from '../../components/BrandLogo'
import { pedido } from '../../api'
import { ThemeToggle } from '../../theme'
import { AppIcon } from '../../components/icons'
import CampoPalavraPasse from '../../components/CampoPalavraPasse'

// Página "Recuperar palavra-passe": abre-se pelo link do email (#/recuperar?codigo=...),
// pedido no "Esqueci-me da palavra-passe" do login.
// POST /recuperacoes/concluir com o código do link e a palavra-passe nova.
// O link é válido durante 1 hora e só serve uma vez.

interface RecuperarPalavraPasseProps {
  codigo: string | null // o código que vem no link (null se o link vier sem ele)
  onEntrar: () => void // vai para o início de sessão
}

const LINK_INVALIDO =
  'O link de recuperação não é válido ou já expirou. Peça um novo.'

const classeCampo =
  'w-full px-3 py-2.5 bg-[var(--surface)] border border-[var(--input-line)] rounded-[5px] text-[13px] text-[var(--ink)] placeholder:text-[var(--muted)] focus:border-[var(--gold)] focus:outline-none focus:ring-2 focus:ring-[var(--gold)]'

export default function RecuperarPalavraPasse({
  codigo,
  onEntrar,
}: RecuperarPalavraPasseProps) {
  const [nova, setNova] = useState('')
  const [confirmar, setConfirmar] = useState('')
  const [aGuardar, setAGuardar] = useState(false)
  const [erro, setErro] = useState(codigo ? '' : LINK_INVALIDO)
  const [alterada, setAlterada] = useState(false)

  const guardar = async (e: React.FormEvent) => {
    e.preventDefault()
    if (!codigo) return
    // As mesmas regras da API: pelo menos 8 caracteres (e no máximo 72)
    if (nova.length < 8) {
      setErro('A palavra-passe nova tem de ter pelo menos 8 caracteres.')
      return
    }
    if (nova !== confirmar) {
      setErro('As palavras-passe não coincidem.')
      return
    }
    setErro('')
    setAGuardar(true)
    try {
      await pedido('POST', '/recuperacoes/concluir', {
        codigo,
        password_nova: nova,
      })
      setAlterada(true)
    } catch (falha) {
      setErro((falha as Error).message)
    } finally {
      setAGuardar(false)
    }
  }

  return (
    <div className="min-h-screen bg-[var(--paper)] text-[var(--ink)] flex items-center justify-center p-4">
      <div className="fixed top-5 right-5">
        <ThemeToggle />
      </div>
      <div className="w-full max-w-sm">
        <div className="flex justify-center mb-10">
          <BrandLogo width={155} />
        </div>
        <div className="bg-[var(--surface)] border border-[var(--line)] rounded-lg p-8 shadow-[var(--shadow)]">
          {alterada ? (
            <div className="text-center space-y-4">
              <div className="w-10 h-10 rounded-full bg-[var(--badge-success-bg)] border border-[var(--badge-success-text)] flex items-center justify-center mx-auto">
                <AppIcon
                  name="check"
                  className="h-5 w-5 text-[var(--badge-success-text)]"
                />
              </div>
              <h2 className="text-[14px] font-serif text-[var(--ink)]">
                Palavra-passe alterada
              </h2>
              <p className="text-[12px] text-[var(--muted)]">
                Já pode entrar com a palavra-passe nova.
              </p>
              <button
                onClick={onEntrar}
                className="w-full py-2.5 bg-[var(--gold)] text-[#181B20] text-[13px] font-semibold rounded-[5px] hover:opacity-90"
              >
                Ir para o início de sessão
              </button>
            </div>
          ) : (
            <>
              <h2 className="text-[15px] font-serif text-[var(--ink)] mb-1">
                Escolher uma palavra-passe nova
              </h2>
              <p className="text-[12px] text-[var(--muted)] mb-6">
                Use pelo menos 8 caracteres.
              </p>
              <form onSubmit={guardar} className="space-y-4">
                <div className="space-y-1">
                  <label
                    htmlFor="recuperar-nova"
                    className="text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider"
                  >
                    Palavra-passe nova
                  </label>
                  <CampoPalavraPasse
                    id="recuperar-nova"
                    required
                    maxLength={72}
                    value={nova}
                    onChange={(e) => setNova(e.target.value)}
                    autoComplete="new-password"
                    disabled={!codigo}
                    className={classeCampo}
                  />
                </div>
                <div className="space-y-1">
                  <label
                    htmlFor="recuperar-confirmar"
                    className="text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider"
                  >
                    Confirmar a palavra-passe nova
                  </label>
                  <CampoPalavraPasse
                    id="recuperar-confirmar"
                    required
                    maxLength={72}
                    value={confirmar}
                    onChange={(e) => setConfirmar(e.target.value)}
                    autoComplete="new-password"
                    disabled={!codigo}
                    className={classeCampo}
                  />
                </div>
                {erro && (
                  <p
                    role="alert"
                    className="px-3 py-2.5 bg-[var(--badge-standby-bg)] dark-error-panel border border-[var(--badge-standby-text)] rounded-[5px] text-[12px] text-[var(--badge-standby-text)] dark-error-text"
                  >
                    {erro}
                  </p>
                )}
                <button
                  type="submit"
                  disabled={aGuardar || !codigo}
                  className="w-full py-2.5 bg-[var(--gold)] text-[#181B20] text-[13px] font-semibold rounded-[5px] hover:opacity-90 disabled:opacity-50"
                >
                  {aGuardar ? 'A guardar...' : 'Guardar palavra-passe'}
                </button>
              </form>
              <button
                onClick={onEntrar}
                className="mt-4 inline-flex items-center gap-1.5 text-[11px] text-[var(--muted)] hover:text-[var(--gold-ink)]"
              >
                <AppIcon name="arrow-left" className="h-3.5 w-3.5" />
                Voltar ao início de sessão
              </button>
            </>
          )}
        </div>
      </div>
    </div>
  )
}
