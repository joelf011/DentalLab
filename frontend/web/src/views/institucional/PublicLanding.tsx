import HERO_IMAGE from '../../assets/hero.jpg'
import mobileLightImg from '../../assets/mobileClaro.jpeg'
import mobileDarkImg from '../../assets/mobileEscuro.jpeg'
import { useEffect, useState, type FormEvent } from 'react'
import { ThemeToggle, useTheme } from '../../theme'
import BrandLogo from '../../components/BrandLogo'
import { AppIcon } from '../../components/icons'
import { pedido } from '../../api'
import type { TipoTrabalhoApi } from '../../conversoes'
import '../PublicLanding.css'

export default function PublicLanding({ onPortal }: { onPortal: () => void }) {
  const { theme } = useTheme()
  const currentMobileScreenshot =
    theme === 'dark' ? mobileDarkImg : mobileLightImg
  // Formulário de contacto: a enviar, e a mensagem que aparece depois (sucesso ou erro)
  const [aEnviar, setAEnviar] = useState(false)
  const [resultado, setResultado] = useState<{
    correu: boolean
    texto: string
  } | null>(null)
  const [imageFailed, setImageFailed] = useState(false)
  // Os serviços da secção "O que fazemos": os tipos de trabalho ativos do catálogo
  // (GET /tipos-trabalho?so_ativos=true, aberta a todos e igual para todos: o service worker guarda-a,
  // por isso os serviços aparecem mesmo sem rede, depois da primeira visita).
  // null = ainda a carregar; se a API falhar (ou não houver nenhum), aparece um aviso.
  const [servicos, setServicos] = useState<TipoTrabalhoApi[] | null>(null)
  useEffect(() => {
    pedido<TipoTrabalhoApi[]>('GET', '/tipos-trabalho?so_ativos=true')
      .then(setServicos)
      .catch(() => setServicos([]))
  }, [])
  useEffect(() => {
    const lightImage = new Image()
    const darkImage = new Image()
    lightImage.src = mobileLightImg
    darkImage.src = mobileDarkImg
  }, [])
  const go = (id: string) =>
    document
      .getElementById(id)
      ?.scrollIntoView({ behavior: 'smooth', block: 'start' })
  // POST /contactos: a API envia a mensagem por email ao laboratório
  // (ao responder, a resposta vai para o email de quem escreveu). Não fica guardada na BD.
  const submit = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault()
    const formulario = event.currentTarget
    const campos = new FormData(formulario)
    const valor = (nome: string) => String(campos.get(nome) ?? '').trim()
    setAEnviar(true)
    setResultado(null)
    try {
      await pedido('POST', '/contactos', {
        clinica: valor('clinic'),
        nome: valor('name'),
        email: valor('email'),
        // o telefone é opcional: vazio, não se envia
        telefone: valor('phone') || undefined,
        assunto: valor('subject'),
        mensagem: valor('message'),
      })
      formulario.reset()
      setResultado({
        correu: true,
        texto:
          'Mensagem enviada. Vamos responder para o seu e-mail com a maior brevidade possível.',
      })
    } catch (erro) {
      setResultado({ correu: false, texto: (erro as Error).message })
    } finally {
      setAEnviar(false)
    }
  }
  return (
    <div className="lab-site" id="inicio">
      <a
        className="lab-skip"
        href="#conteudo"
        onClick={(event) => {
          event.preventDefault()
          go('conteudo')
          document.getElementById('conteudo')?.focus()
        }}
      >
        Saltar para o conteúdo
      </a>
      <header className="lab-nav">
        <div className="lab-wrap lab-nav-inner">
          <button
            className="lab-brand"
            onClick={() => go('inicio')}
            aria-label="Voltar ao início"
          >
            <BrandLogo width={112} />
          </button>
          <nav aria-label="Navegação principal" className="lab-nav-links">
            <button onClick={() => go('aplicacao')}>A aplicação</button>
            <button onClick={() => go('trabalhos')}>O que fazemos</button>
            <button onClick={() => go('contacto')}>Contacto</button>
          </nav>
          <div className="lab-nav-actions">
            <ThemeToggle />
            <button onClick={onPortal} className="lab-button lab-button-small">
              Aceder ao portal{' '}
              <AppIcon
                name="arrow-up-right"
                className="inline-block h-3.5 w-3.5 align-[-2px]"
              />
            </button>
          </div>
        </div>
      </header>
      <main id="conteudo" tabIndex={-1}>
        <section className="lab-wrap lab-hero">
          <div className="lab-hero-copy">
            <p className="lab-eyebrow">Laboratório de Prótese Dentária</p>
            <h1>
              O detalhe faz
              <br />o <em>sorriso.</em>
            </h1>
            <p className="lab-intro">
              Próteses dentárias feitas à medida.
              <br />
              Para clínicas e consultórios que cuidam de cada detalhe.
            </p>
            <button className="lab-button" onClick={() => go('contacto')}>
              Contacto{' '}
              <AppIcon
                name="arrow-up-right"
                className="inline-block h-3.5 w-3.5 align-[-2px]"
              />
            </button>
          </div>
          <figure className="lab-hero-image">
            {!imageFailed ? (
              <img
                src={HERO_IMAGE}
                alt="Mãos com luvas a trabalhar num modelo de arcada dentária"
                fetchPriority="high"
                onError={() => setImageFailed(true)}
              />
            ) : (
              <div className="lab-image-fallback">
                <BrandLogo width={230} />
                <p>Prótese dentária feita à medida.</p>
              </div>
            )}
            <figcaption>
              <span>Da clínica ao laboratório.</span>
              <strong>Cuidado em cada etapa.</strong>
            </figcaption>
          </figure>
        </section>

        <section className="lab-app-section" id="aplicacao">
          <div className="lab-wrap lab-app-grid">
            <div className="lab-app-copy">
              <p className="lab-eyebrow">O laboratório, mais perto</p>
              <h2>
                As suas encomendas.
                <br />
                <em>Na palma da mão.</em>
              </h2>
              <p>
                Crie encomendas, envie fotografias e ficheiros e acompanhe os
                seus trabalhos. Com a aplicação, a sua clínica mantém o contacto
                com o laboratório num só lugar.
              </p>
              <ul className="lab-benefits">
                <li>
                  <AppIcon name="plus" />
                  Crie encomendas com vários trabalhos
                </li>
                <li>
                  <AppIcon name="layers" />
                  Acompanhe o estado de cada encomenda
                </li>
                <li>
                  <AppIcon name="file-text" />
                  Partilhe informação com o laboratório
                </li>
              </ul>
            </div>
            <figure className="lab-app-visual">
              <div
                className="lab-live-phone"
                role="img"
                aria-label="Ecrã inicial da aplicação da clínica"
              >
                <div
                  className="mobile-device-frame lab-live-device"
                  aria-hidden="true"
                  style={{ padding: 0, overflow: 'hidden' }}
                >
                  <img
                    src={currentMobileScreenshot}
                    alt="Ecrã inicial da aplicação"
                    decoding="async"
                    style={{
                      width: '100%',
                      height: '100%',
                      objectFit: 'cover',
                      objectPosition: 'top',
                      display: 'block',
                    }}
                  />
                </div>
              </div>
              <figcaption className="lab-preview-caption">
                Ecrã inicial da aplicação da clínica.
              </figcaption>
            </figure>
          </div>
        </section>

        <section className="lab-wrap lab-services" id="trabalhos">
          <div className="lab-section-heading">
            <div>
              <p className="lab-eyebrow">O que fazemos</p>
              <h2>
                Um trabalho para
                <br />
                <em>cada necessidade.</em>
              </h2>
            </div>
            <p>
              Produzimos soluções de prótese dentária a partir das indicações da
              sua clínica. Conheça os tipos de trabalho disponíveis no nosso
              catálogo.
            </p>
          </div>
          <div className="lab-services-grid">
            {servicos?.map((tipo, index) => (
              <article key={tipo.id} className="lab-service">
                <span>{String(index + 1).padStart(2, '0')}</span>
                <h3>{tipo.nome}</h3>
                <AppIcon name="layers" />
              </article>
            ))}
          </div>
          {servicos?.length === 0 && (
            <p className="lab-services-note">
              O catálogo não está disponível de momento.
            </p>
          )}
          <p className="lab-services-note">
            Tem dúvidas sobre um trabalho?{' '}
            <button onClick={() => go('contacto')}>
              Fale connosco{' '}
              <AppIcon
                name="arrow-right"
                className="inline-block h-3.5 w-3.5 align-[-2px]"
              />
            </button>
          </p>
        </section>

        <section className="lab-contact-section" id="contacto">
          <div className="lab-wrap lab-contact-grid">
            <div>
              <p className="lab-eyebrow">Contacto</p>
              <h2>
                Vamos falar
                <br />
                <em>do próximo trabalho?</em>
              </h2>
              <p className="lab-contact-intro">
                Peça informações sobre os nossos trabalhos ou esclareça dúvidas
                antes de criar uma encomenda.
              </p>
            </div>
            <form onSubmit={submit} className="lab-contact-form">
              <div className="lab-form-grid">
                <label>
                  Clínica ou consultório
                  <input
                    name="clinic"
                    required
                    maxLength={150}
                    autoComplete="organization"
                    placeholder="Nome da clínica"
                  />
                </label>
                <label>
                  Nome de contacto
                  <input
                    name="name"
                    required
                    maxLength={150}
                    autoComplete="name"
                    placeholder="O seu nome"
                  />
                </label>
                <label>
                  E-mail
                  <input
                    name="email"
                    required
                    maxLength={254}
                    type="email"
                    autoComplete="email"
                    placeholder="nome@clinica.pt"
                  />
                </label>
                <label>
                  Telefone <span>(opcional)</span>
                  <input
                    name="phone"
                    maxLength={20}
                    type="tel"
                    autoComplete="tel"
                    placeholder="Número de contacto"
                  />
                </label>
                <label className="lab-field-wide">
                  Assunto
                  <select name="subject" required defaultValue="">
                    <option value="" disabled>
                      Como podemos ajudar?
                    </option>
                    <option>Informações sobre trabalhos</option>
                    <option>Pedido de orçamento</option>
                    <option>Outro assunto</option>
                  </select>
                </label>
                <label className="lab-field-wide">
                  Mensagem
                  <textarea
                    name="message"
                    required
                    maxLength={5000}
                    rows={4}
                    placeholder="Conte-nos o que precisa…"
                  />
                </label>
              </div>
              <p className="lab-form-help">
                Não inclua dados pessoais de pacientes nesta mensagem. Ao
                enviar, aceita a{' '}
                <a href="#/privacidade">Política de Privacidade</a>.
              </p>
              <button className="lab-button" type="submit" disabled={aEnviar}>
                {aEnviar ? 'A enviar…' : 'Enviar mensagem'}{' '}
                <AppIcon
                  name="arrow-up-right"
                  className="inline-block h-3.5 w-3.5 align-[-2px]"
                />
              </button>
              {resultado && (
                <p
                  role={resultado.correu ? 'status' : 'alert'}
                  className={
                    resultado.correu
                      ? 'lab-form-feedback'
                      : 'lab-form-feedback lab-form-feedback-erro'
                  }
                >
                  {resultado.texto}
                </p>
              )}
            </form>
          </div>
        </section>
      </main>
      <footer className="lab-footer">
        <div className="lab-wrap lab-footer-main">
          <div>
            <BrandLogo width={135} />
            <p>
              Laboratório Catarina Domingos
              <br />
              Prótese dentária feita à medida.
            </p>
          </div>
          <nav aria-label="Navegação do rodapé">
            <h3>Explore</h3>
            <button onClick={() => go('aplicacao')}>A plataforma</button>
            <button onClick={() => go('trabalhos')}>Os nossos trabalhos</button>
            <button onClick={() => go('contacto')}>Contacto</button>
          </nav>
          <nav aria-label="Acesso ao portal">
            <h3>A sua clínica</h3>
            <button onClick={onPortal}>Aceder ao portal</button>
          </nav>
          <nav aria-label="Informação legal">
            <h3>Legal</h3>
            <a href="#/privacidade">Política de Privacidade</a>
            <a href="#/cookies">Cookies</a>
            <a href="#/termos">Termos de utilização</a>
            <a
              href="https://www.livroreclamacoes.pt/Inicio/"
              target="_blank"
              rel="noreferrer"
            >
              Livro de Reclamações
            </a>
          </nav>
        </div>
        <div className="lab-wrap lab-footer-bottom">
          <span>
            © {new Date().getFullYear()} Laboratório Catarina Domingos
          </span>
          <span>Todos os direitos reservados.</span>
          <button onClick={() => go('inicio')}>
            Voltar ao topo{' '}
            <AppIcon
              name="arrow-up"
              className="inline-block h-3.5 w-3.5 align-[-2px]"
            />
          </button>
        </div>
      </footer>
    </div>
  )
}
