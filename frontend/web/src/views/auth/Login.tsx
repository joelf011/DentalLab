import BrandLogo from '../../components/BrandLogo'
import { useState } from 'react'
import type { User } from '../../data'
import { pedido } from '../../api'
import { paraUser, type UtilizadorSessaoApi } from '../../conversoes'

import { ThemeToggle } from '../../theme'
import { AppIcon } from '../../components/icons'
import CampoPalavraPasse from '../../components/CampoPalavraPasse'

interface LoginProps {
  onLogin: (user: User) => void
  onBack: () => void
  onSwitchApp?: () => void
}

export default function Login({ onLogin, onBack, onSwitchApp }: LoginProps) {
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState('')
  const [loading, setLoading] = useState(false)
  const [showForgot, setShowForgot] = useState(false)
  const [forgotSent, setForgotSent] = useState(false)
  // Recuperar a palavra-passe: o email, a enviar, e o erro (ex.: sem ligação)
  const [forgotEmail, setForgotEmail] = useState('')
  const [forgotLoading, setForgotLoading] = useState(false)
  const [forgotError, setForgotError] = useState('')

  // POST /sessao: a API guarda a sessão num cookie e devolve quem entrou.
  // 401 = email ou palavra-passe errados; 403 = conta desativada ou por aprovar.
  // Nos dois casos, a mensagem da API já vem pronta a mostrar.
  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    setError('')
    setLoading(true)
    try {
      const utilizador = await pedido<UtilizadorSessaoApi>('POST', '/sessao', {
        email: email.trim(),
        password,
      })
      onLogin(paraUser(utilizador))
    } catch (erro) {
      setError((erro as Error).message)
    } finally {
      setLoading(false)
    }
  }

  // POST /recuperacoes: se o email tiver conta, a API envia-lhe um link (válido 1 hora)
  // para escolher uma palavra-passe nova (página Recuperar palavra-passe).
  // A resposta é sempre a mesma, haja ou não conta com esse email.
  const handleForgot = async (e: React.FormEvent) => {
    e.preventDefault()
    setForgotError('')
    setForgotLoading(true)
    try {
      await pedido('POST', '/recuperacoes', { email: forgotEmail.trim() })
      setForgotSent(true)
    } catch (erro) {
      setForgotError((erro as Error).message)
    } finally {
      setForgotLoading(false)
    }
  }

  // Volta ao início de sessão, com o formulário de recuperação limpo
  const closeForgot = () => {
    setShowForgot(false)
    setForgotSent(false)
    setForgotEmail('')
    setForgotError('')
  }

  if (showForgot) {
    return (
      <div className="min-h-screen bg-[var(--paper)] text-[var(--ink)] flex items-center justify-center p-4">
        <div className="w-full max-w-sm">
          <div className="flex justify-center mb-10">
            <BrandLogo width={155} />
          </div>
          <div className="bg-[var(--surface)] border border-[var(--line)] rounded-lg p-8 shadow-[var(--shadow)]">
            {forgotSent ? (
              <div className="text-center space-y-4">
                <div className="w-10 h-10 rounded-full bg-[var(--badge-success-bg)] border border-[var(--badge-success-text)] flex items-center justify-center mx-auto">
                  <AppIcon
                    name="check"
                    className="h-5 w-5 text-[var(--badge-success-text)]"
                  />
                </div>
                <h2 className="text-[14px] font-serif text-[var(--ink)]">
                  Pedido enviado
                </h2>
                <p className="text-[12px] text-[var(--muted)]">
                  Se o e-mail tiver conta, vai receber um link para escolher uma
                  palavra-passe nova. O link é válido durante 1 hora. Se não o
                  encontrar, veja também a pasta de spam.
                </p>
                <button
                  onClick={closeForgot}
                  className="inline-flex items-center gap-1.5 text-[12px] text-[var(--gold-ink)] hover:opacity-80"
                >
                  <AppIcon name="arrow-left" className="h-3.5 w-3.5" />
                  Voltar ao início de sessão
                </button>
              </div>
            ) : (
              <>
                <h2 className="text-[15px] font-serif text-[var(--ink)] mb-1">
                  Recuperar acesso
                </h2>
                <p className="text-[12px] text-[var(--muted)] mb-6">
                  Introduza o e-mail da sua conta para receber um link de
                  recuperação.
                </p>
                <form onSubmit={handleForgot} className="space-y-4">
                  <div className="space-y-1">
                    <label
                      htmlFor="recuperar-email"
                      className="text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider"
                    >
                      E-mail
                    </label>
                    <input
                      id="recuperar-email"
                      type="email"
                      required
                      maxLength={254}
                      value={forgotEmail}
                      onChange={(e) => setForgotEmail(e.target.value)}
                      placeholder="nome@laboratorio.pt"
                      autoComplete="email"
                      className="w-full px-3 py-2.5 bg-[var(--surface)] border border-[var(--input-line)] rounded-[5px] text-[13px] text-[var(--ink)] placeholder:text-[var(--muted)] focus:border-[var(--gold)] focus:outline-none focus:ring-2 focus:ring-[var(--gold)]"
                    />
                  </div>
                  {forgotError && (
                    <p
                      role="alert"
                      className="px-3 py-2.5 bg-[var(--badge-standby-bg)] dark-error-panel border border-[var(--badge-standby-text)] rounded-[5px] text-[12px] text-[var(--badge-standby-text)] dark-error-text"
                    >
                      {forgotError}
                    </p>
                  )}
                  <button
                    type="submit"
                    disabled={forgotLoading}
                    className="w-full py-2.5 bg-[var(--gold)] text-[#181B20] text-[13px] font-semibold rounded-[5px] hover:opacity-90 disabled:opacity-50"
                  >
                    {forgotLoading ? 'A enviar...' : 'Enviar link'}
                  </button>
                </form>
                <button
                  onClick={closeForgot}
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

  return (
    <div className="min-h-screen bg-[var(--paper)] text-[var(--ink)] flex items-center justify-center px-5 py-20 relative">
      <div className="fixed top-5 left-5">
        <button
          onClick={onBack}
          className="inline-flex items-center gap-1.5 text-[11px] text-[var(--muted)] hover:text-[var(--gold-ink)]"
        >
          <AppIcon name="arrow-left" className="h-3.5 w-3.5" />
          Voltar ao website
        </button>
      </div>
      <div className="fixed top-5 right-5">
        <ThemeToggle />
      </div>

      <div className="login-card w-full">
        <div className="flex justify-center mb-7">
          <BrandLogo width={155} />
        </div>
        <div className="text-center mb-7">
          <p className="text-[10px] font-semibold text-[var(--gold-ink)] uppercase tracking-[0.16em]">
            Laboratório de Prótese Dentária
          </p>
          <h1 className="text-[27px] font-medium text-[var(--ink)] mt-2">
            Bem-vindo
          </h1>
          <p className="text-[12px] text-[var(--muted)] mt-1"></p>
        </div>

        <form onSubmit={handleSubmit} className="space-y-4">
          <div className="space-y-2">
            <label
              htmlFor="entrar-email"
              className="text-[11px] font-medium text-[var(--ink)]"
            >
              E-mail
            </label>
            <input
              id="entrar-email"
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              required
              placeholder="nome@laboratorio.pt"
              autoComplete="username"
              className="w-full min-h-11 px-4 py-3 bg-[var(--surface)] border border-[var(--input-line)] rounded-[5px] text-[13px] text-[var(--ink)] placeholder:text-[var(--muted)] focus:border-[var(--gold)] focus:outline-none focus:ring-2 focus:ring-[var(--gold)] focus:ring-offset-2"
            />
          </div>

          <div className="space-y-2">
            <label
              htmlFor="entrar-palavra-passe"
              className="text-[11px] font-medium text-[var(--ink)]"
            >
              Palavra-passe
            </label>
            <CampoPalavraPasse
              id="entrar-palavra-passe"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              required
              placeholder="••••••••"
              autoComplete="current-password"
              className="w-full min-h-11 px-4 py-3 bg-[var(--surface)] border border-[var(--input-line)] rounded-[5px] text-[13px] text-[var(--ink)] placeholder:text-[var(--muted)] focus:border-[var(--gold)] focus:outline-none focus:ring-2 focus:ring-[var(--gold)] focus:ring-offset-2"
            />
          </div>

          {error && (
            <div className="flex items-center gap-2 px-3 py-2.5 bg-[var(--badge-standby-bg)] dark-error-panel border border-[var(--badge-standby-text)] rounded-[5px]">
              <AppIcon
                name="x"
                className="h-3.5 w-3.5 text-[var(--badge-standby-text)] dark-error-text"
              />
              <p className="text-[12px] text-[var(--badge-standby-text)] dark-error-text">
                {error}
              </p>
            </div>
          )}

          <button
            type="submit"
            disabled={loading}
            className="w-full py-3 bg-[var(--gold)] text-[#181B20] text-[13px] font-bold rounded-[5px] hover:opacity-90 disabled:opacity-50 flex items-center justify-center gap-2 shadow-sm"
          >
            {loading ? (
              <>
                <AppIcon name="loader" className="h-4 w-4 animate-spin" />
                <span>A verificar...</span>
              </>
            ) : (
              'Entrar'
            )}
          </button>

          <button
            type="button"
            onClick={() => setShowForgot(true)}
            className="w-full text-center text-[12px] font-medium text-[var(--muted)] hover:text-[var(--ink)]"
          >
            Esqueci-me da palavra-passe
          </button>
        </form>

        <nav
          aria-label="Informação legal"
          className="mt-6 flex flex-wrap justify-center gap-x-4 gap-y-1 text-[11px] text-[var(--muted)]"
        >
          <a href="#/privacidade" className="hover:text-[var(--ink)]">
            Privacidade
          </a>
          <a href="#/cookies" className="hover:text-[var(--ink)]">
            Cookies
          </a>
          <a href="#/termos" className="hover:text-[var(--ink)]">
            Termos
          </a>
        </nav>

        {onSwitchApp && (
          <button
            onClick={onSwitchApp}
            className="mt-5 w-full py-2 inline-flex items-center justify-center gap-1.5 text-[12px] text-[var(--muted)] hover:text-[var(--gold-ink)] transition-colors"
          >
            Aceder à aplicação móvel
            <AppIcon name="arrow-right" className="h-3.5 w-3.5" />
          </button>
        )}
      </div>
    </div>
  )
}
