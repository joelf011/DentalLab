import { useEffect, useState } from 'react'
import BrandLogo from '../../components/BrandLogo'
import { ThemeToggle } from '../../theme'
import { pedido } from '../../api'
import {
  PAGINAS_LEGAIS,
  ULTIMA_ATUALIZACAO,
  textosLegais,
  type DadosLaboratorio,
  type PaginaLegalId,
} from '../../textosLegais'

// Enquanto GET /laboratorio não responde (ou se falhar), os textos levam só o nome
const LABORATORIO_POR_OMISSAO: DadosLaboratorio = {
  nome: 'Laboratório Catarina Domingos',
}

// As páginas Privacidade, Cookies e Termos (#/privacidade, #/cookies, #/termos).
// Abrem-se com ou sem sessão; "Voltar" leva à página de onde se veio (início ou portal).
export default function PaginaLegal({
  pagina,
  onVoltar,
}: {
  pagina: PaginaLegalId
  onVoltar: () => void
}) {
  const [lab, setLab] = useState(LABORATORIO_POR_OMISSAO)

  useEffect(() => {
    let atual = true
    pedido<DadosLaboratorio>('GET', '/laboratorio')
      .then((dados) => {
        if (atual) setLab(dados)
      })
      .catch(() => {
        // Fica o nome por omissão
      })
    return () => {
      atual = false
    }
  }, [])

  // Ao mudar de página, volta ao topo
  useEffect(() => {
    window.scrollTo(0, 0)
  }, [pagina])

  const titulo = PAGINAS_LEGAIS.find((p) => p.id === pagina)?.titulo ?? ''
  const seccoes = textosLegais(pagina, lab)

  return (
    <div className="min-h-screen bg-[var(--paper)] text-[var(--ink)]">
      <header className="border-b border-[var(--line)] bg-[var(--surface)]">
        <div className="max-w-3xl mx-auto flex items-center justify-between gap-4 px-5 py-4">
          <a href="#/" aria-label="Voltar ao início">
            <BrandLogo width={104} />
          </a>
          <div className="flex items-center gap-3">
            <ThemeToggle />
            <button
              onClick={onVoltar}
              className="min-h-10 px-4 rounded-lg border border-[var(--line)] text-[13px] font-semibold hover:border-[var(--gold)]"
            >
              Voltar
            </button>
          </div>
        </div>
      </header>

      <main className="max-w-3xl mx-auto px-5 py-10">
        <nav
          aria-label="Páginas legais"
          className="flex flex-wrap gap-2 mb-8 text-[12px]"
        >
          {PAGINAS_LEGAIS.map((p) => (
            <a
              key={p.id}
              href={`#/${p.id}`}
              aria-current={p.id === pagina ? 'page' : undefined}
              className={`px-3 py-1.5 rounded-full border ${
                p.id === pagina
                  ? 'border-[var(--gold)] bg-[var(--gold-soft)] text-[var(--gold-ink)] font-semibold'
                  : 'border-[var(--line)] text-[var(--muted)] hover:text-[var(--ink)]'
              }`}
            >
              {p.titulo}
            </a>
          ))}
        </nav>

        <h1 className="text-[28px] font-serif leading-tight">{titulo}</h1>
        <p className="text-[12px] text-[var(--muted)] mt-2">
          Última atualização: {ULTIMA_ATUALIZACAO}
        </p>

        <div className="mt-8 space-y-8">
          {seccoes.map((seccao) => (
            <section key={seccao.titulo} className="space-y-3">
              <h2 className="text-[17px] font-semibold">{seccao.titulo}</h2>
              {seccao.blocos.map((bloco, i) =>
                typeof bloco === 'string' ? (
                  <p
                    key={i}
                    className="text-[14px] leading-relaxed text-[var(--ink)]"
                  >
                    {bloco}
                  </p>
                ) : (
                  <ul
                    key={i}
                    className="list-disc pl-5 space-y-1.5 text-[14px] leading-relaxed"
                  >
                    {bloco.map((item) => (
                      <li key={item}>{item}</li>
                    ))}
                  </ul>
                ),
              )}
            </section>
          ))}
        </div>
      </main>

      <footer className="border-t border-[var(--line)]">
        <div className="max-w-3xl mx-auto flex flex-wrap items-center justify-between gap-3 px-5 py-6 text-[12px] text-[var(--muted)]">
          <span>
            © {new Date().getFullYear()} {lab.nome}
          </span>
          <a
            href="https://www.livroreclamacoes.pt/Inicio/"
            target="_blank"
            rel="noreferrer"
            className="hover:text-[var(--ink)] underline-offset-2 hover:underline"
          >
            Livro de Reclamações
          </a>
        </div>
      </footer>
    </div>
  )
}
