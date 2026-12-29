import { useState, type InputHTMLAttributes } from 'react'
import { AppIcon } from './icons'

// Campo de palavra-passe com o botão do olho, para mostrar ou esconder o que se escreveu.
// Recebe os mesmos atributos de um <input> (menos o type, que é o botão que escolhe).
// Exemplo: <CampoPalavraPasse id="pp" value={pp} onChange={(e) => setPp(e.target.value)} className={campo} />
export default function CampoPalavraPasse({
  className = '',
  ...atributos
}: Omit<InputHTMLAttributes<HTMLInputElement>, 'type'>) {
  const [visivel, setVisivel] = useState(false)
  const texto = visivel ? 'Esconder a palavra-passe' : 'Mostrar a palavra-passe'

  return (
    <div className="relative">
      {/* pr-11: espaço à direita para o botão não tapar o que se escreve */}
      <input
        {...atributos}
        type={visivel ? 'text' : 'password'}
        className={`${className} pr-11`}
      />
      <button
        type="button"
        onClick={() => setVisivel((atual) => !atual)}
        disabled={atributos.disabled}
        aria-label={texto}
        title={texto}
        className="absolute inset-y-0 right-0 flex w-11 items-center justify-center rounded-r-[5px] text-[var(--muted)] hover:text-[var(--ink)] cursor-pointer focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--gold)] disabled:cursor-not-allowed disabled:opacity-50"
      >
        <AppIcon name={visivel ? 'eye-off' : 'eye'} className="h-4 w-4" />
      </button>
    </div>
  )
}
