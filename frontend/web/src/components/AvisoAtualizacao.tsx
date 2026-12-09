import { useEffect, useRef, useState } from 'react'

// Liga o service worker do site (src/sw.js) e mostra um aviso quando há uma versão nova do site.
// A versão nova não entra sozinha: fica à espera até a pessoa carregar em "Atualizar a aplicação"
// (assim ninguém perde o que estava a escrever). Aí, a versão nova toma conta do site e a página recarrega.
// Só funciona no site publicado (npm run build): no PC (npm run dev) não há service worker.
//
// Está em main.tsx, por cima de todas as páginas.
export default function AvisoAtualizacao() {
  // A versão nova que está à espera (null = não há nenhuma)
  const [novaVersao, setNovaVersao] = useState<ServiceWorker | null>(null)
  // true depois de carregar no botão: só aí a página recarrega quando a versão nova entra
  const aAtualizar = useRef(false)

  useEffect(() => {
    if (!('serviceWorker' in navigator) || !import.meta.env.PROD) return

    // Quando a versão nova toma conta do site, recarrega a página para usar os ficheiros novos
    const aoMudarVersao = () => {
      if (aAtualizar.current) window.location.reload()
    }
    navigator.serviceWorker.addEventListener('controllerchange', aoMudarVersao)

    let verificacao: number | undefined
    navigator.serviceWorker
      .register('/sw.js')
      .then((registo) => {
        // Já havia uma versão nova à espera (ex.: descarregada noutra visita)
        if (registo.waiting && navigator.serviceWorker.controller) {
          setNovaVersao(registo.waiting)
        }
        // Começou a instalar-se uma versão nova: quando acabar, mostra o aviso.
        // (Sem controller, é a primeira visita: não há versão antiga a substituir.)
        registo.addEventListener('updatefound', () => {
          const instalar = registo.installing
          instalar?.addEventListener('statechange', () => {
            if (
              instalar.state === 'installed' &&
              navigator.serviceWorker.controller
            ) {
              setNovaVersao(instalar)
            }
          })
        })
        // O navegador procura uma versão nova sempre que o site abre;
        // como o site pode ficar aberto o dia todo, procura também de hora a hora.
        verificacao = window.setInterval(
          () => registo.update().catch(() => undefined),
          60 * 60 * 1000,
        )
      })
      .catch(() => undefined) // sem service worker, o site funciona na mesma (só não abre sem rede)

    return () => {
      navigator.serviceWorker.removeEventListener(
        'controllerchange',
        aoMudarVersao,
      )
      window.clearInterval(verificacao)
    }
  }, [])

  function atualizar() {
    aAtualizar.current = true
    novaVersao?.postMessage({ tipo: 'ativar' }) // o sw.js responde com skipWaiting()
  }

  if (!novaVersao) return null

  return (
    <div
      role="status"
      className="fixed bottom-4 right-4 left-4 sm:left-auto z-[100] sm:max-w-sm rounded-xl border border-[var(--line)] bg-[var(--surface)] text-[var(--ink)] shadow-lg p-4 flex flex-wrap items-center gap-3"
    >
      <p className="flex-1 min-w-40 text-[13px]">Há uma versão nova do site.</p>
      <button
        type="button"
        onClick={atualizar}
        className="min-h-10 rounded-lg bg-[var(--gold)] px-4 text-[#181B20] text-[13px] font-bold"
      >
        Atualizar a aplicação
      </button>
    </div>
  )
}
