import BrandLogo from '../../components/BrandLogo'
import FormularioPalavraPasse from '../../components/FormularioPalavraPasse'
import { ThemeToggle } from '../../theme'

// Quem entra com uma palavra-passe temporária (dada pelo Administrador, ou a provisória
// do admin) tem de escolher uma nova antes de continuar, como na app.
// A palavra-passe atual é a temporária com que acabou de entrar.

interface PalavraPasseTemporariaProps {
  nome: string // o nome de quem entrou
  onMudada: () => void // a palavra-passe já mudou: segue para o início do perfil
  onSair: () => void // terminar sessão sem mudar
}

export default function PalavraPasseTemporaria({
  nome,
  onMudada,
  onSair,
}: PalavraPasseTemporariaProps) {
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
          <h1 className="text-[15px] font-serif text-[var(--ink)] mb-1">
            Escolher uma palavra-passe nova
          </h1>
          <p className="text-[12px] text-[var(--muted)] mb-6">
            Olá, {nome}. Entrou com uma palavra-passe temporária. Para
            continuar, escolha uma nova, com pelo menos 8 caracteres.
          </p>
          <FormularioPalavraPasse aoMudar={onMudada} />
          <button
            type="button"
            onClick={onSair}
            className="mt-5 text-[12px] text-[var(--muted)] hover:text-[var(--ink)] underline cursor-pointer"
          >
            Terminar sessão
          </button>
        </div>
      </div>
    </div>
  )
}
