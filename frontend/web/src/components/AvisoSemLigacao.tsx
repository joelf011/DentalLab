import { useEffect, useState } from 'react'

// Aviso no topo do site quando a API não responde e o ecrã está a mostrar a cópia local
// (copiaLocal.ts, usada pelo pedido() do api.ts). Diz de quando é a cópia e que as alterações
// não ficam guardadas. Desaparece quando a API volta a responder.
//
// Está em main.tsx, por cima de todas as páginas.
export default function AvisoSemLigacao() {
  // A data da cópia que está a ser mostrada (null = os dados vêm da API)
  const [copiaDe, setCopiaDe] = useState<string | null>(null)

  useEffect(() => {
    const aoMudar = (evento: Event) => {
      setCopiaDe((evento as CustomEvent<string | null>).detail)
    }
    window.addEventListener('copia-local', aoMudar)
    return () => window.removeEventListener('copia-local', aoMudar)
  }, [])

  if (!copiaDe) return null

  const quando = new Date(copiaDe).toLocaleString('pt-PT', {
    day: '2-digit',
    month: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
  })

  return (
    <div
      role="status"
      className="fixed top-2 left-1/2 -translate-x-1/2 z-[100] w-[calc(100%-1rem)] max-w-xl rounded-xl border border-[var(--line)] bg-[var(--surface)] text-[var(--ink)] shadow-lg px-4 py-3 flex flex-wrap items-center gap-3"
    >
      <p className="flex-1 min-w-48 text-[13px]">
        <strong>Sem ligação.</strong> Está a ver uma cópia de {quando}. As
        alterações não ficam guardadas.
      </p>
      <button
        type="button"
        onClick={() => window.location.reload()}
        className="min-h-9 rounded-lg border border-[var(--line)] px-3 text-[12px] font-semibold"
      >
        Tentar outra vez
      </button>
    </div>
  )
}
