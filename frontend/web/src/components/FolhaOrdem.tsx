import { useEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'
import { pedido } from '../api'
import { formatarDia, type OrdemApi } from '../conversoes'
import type { WorkOrder } from '../data'
import './FolhaOrdem.css'

// Imprimir a ordem de trabalho: uma folha A4 limpa, que acompanha o trabalho na bancada.
// Ao montar, pede os dados do laboratório (GET /laboratorio), abre a janela de impressão
// (window.print) e, quando ela fecha, chama onFim. No ecrã a folha não aparece (FolhaOrdem.css).
//
// Exemplo: {aImprimir && <ImprimirOrdem ordem={ordem} onFim={() => setAImprimir(false)} />}
//
// trabalhosComEtapas (opcional, só no laboratório): os trabalhos da lista das Encomendas,
// que trazem as etapas. A API da ordem não as traz, porque a clínica também a usa.
// Com eles, a folha mostra as etapas de cada trabalho, com uma coluna "Visto" para assinar.

// Os dados do laboratório para o cabeçalho (GET /laboratorio)
interface LaboratorioApi {
  nome: string
  nif?: string | null
  morada?: string | null
  telefone?: string | null
  email?: string | null
}

// Enquanto a rota GET /laboratorio não responder, o cabeçalho leva só o nome
const LABORATORIO_POR_OMISSAO: LaboratorioApi = {
  nome: 'Laboratório Catarina Domingos',
}

export default function ImprimirOrdem({
  ordem,
  trabalhosComEtapas,
  onFim,
}: {
  ordem: OrdemApi
  trabalhosComEtapas?: WorkOrder[]
  onFim: () => void
}) {
  const [laboratorio, setLaboratorio] = useState<LaboratorioApi | null>(null)
  const [impressoA] = useState(() => new Date().toLocaleDateString('pt-PT'))
  // guarda o onFim mais recente, para a impressão abrir uma só vez
  const fim = useRef(onFim)
  useEffect(() => {
    fim.current = onFim
  }, [onFim])

  useEffect(() => {
    pedido<LaboratorioApi>('GET', '/laboratorio')
      .then(setLaboratorio)
      .catch(() => setLaboratorio(LABORATORIO_POR_OMISSAO))
  }, [])

  // Com a folha já desenhada, abre a impressão; quando a janela fecha, acabou
  useEffect(() => {
    if (!laboratorio) return
    const acabar = () => fim.current()
    window.addEventListener('afterprint', acabar)
    window.print()
    return () => window.removeEventListener('afterprint', acabar)
  }, [laboratorio])

  if (!laboratorio) return null

  // a folha fica diretamente no <body>, para o CSS de impressão esconder todo o resto
  return createPortal(
    <FolhaOrdem
      ordem={ordem}
      trabalhosComEtapas={trabalhosComEtapas}
      laboratorio={laboratorio}
      impressoA={impressoA}
    />,
    document.body,
  )
}

function Campo({ nome, valor }: { nome: string; valor: string }) {
  return (
    <div className="folha-campo">
      <span>{nome}</span>
      <strong>{valor || '—'}</strong>
    </div>
  )
}

// Uma data com hora da API (ISO) para mostrar: 01/12/2026
function dia(data: string | null) {
  return data ? new Date(data).toLocaleDateString('pt-PT') : ''
}

export function FolhaOrdem({
  ordem,
  trabalhosComEtapas,
  laboratorio,
  impressoA,
}: {
  ordem: OrdemApi
  trabalhosComEtapas?: WorkOrder[]
  laboratorio: LaboratorioApi
  impressoA: string
}) {
  // As etapas de um trabalho da ordem. Na lista, o id é texto; na ordem, é um número.
  const etapasDe = (id: number) =>
    trabalhosComEtapas?.find((w) => String(w.id) === String(id))?.steps ?? []

  const contactos = [
    laboratorio.morada,
    laboratorio.telefone,
    laboratorio.email,
    laboratorio.nif ? `NIF ${laboratorio.nif}` : null,
  ].filter(Boolean)

  const paciente = [
    ordem.sexo_paciente === 'M'
      ? 'Masculino'
      : ordem.sexo_paciente === 'F'
        ? 'Feminino'
        : null,
    ordem.idade_paciente !== null ? `${ordem.idade_paciente} anos` : null,
  ]
    .filter(Boolean)
    .join(', ')

  return (
    <div className="folha-ordem">
      <header className="folha-cabecalho">
        <div>
          <p className="folha-laboratorio-nome">{laboratorio.nome}</p>
          {contactos.length > 0 && (
            <p className="folha-laboratorio-dados">{contactos.join(' · ')}</p>
          )}
        </div>
        <div className="folha-referencia">
          <p>Ordem de trabalho</p>
          <p className="folha-numero">{ordem.referencia}</p>
          <p>{ordem.estado}</p>
        </div>
      </header>

      <section className="folha-seccao">
        <h2 className="folha-titulo">Clínica e paciente</h2>
        <div className="folha-campos">
          <Campo nome="Clínica" valor={ordem.cliente} />
          <Campo
            nome="Médico responsável"
            valor={ordem.nome_medico_responsavel}
          />
          <Campo nome="Pedido por" valor={ordem.criado_por} />
          <Campo nome="Paciente" valor={ordem.nome_paciente ?? ''} />
          <Campo nome="Sexo e idade" valor={paciente} />
          <Campo
            nome="Próxima consulta"
            valor={
              ordem.data_proxima_consulta
                ? formatarDia(ordem.data_proxima_consulta)
                : ''
            }
          />
        </div>
      </section>

      <section className="folha-seccao">
        <h2 className="folha-titulo">Datas</h2>
        <div className="folha-campos">
          <Campo nome="Criada" valor={dia(ordem.data_criacao)} />
          <Campo nome="Aceite" valor={dia(ordem.data_aceitacao)} />
          <Campo
            nome="Prazo de entrega"
            valor={ordem.prazo_entrega ? formatarDia(ordem.prazo_entrega) : ''}
          />
        </div>
      </section>

      <section className="folha-seccao folha-seccao-trabalhos">
        <h2 className="folha-titulo">
          Trabalhos ({ordem.trabalhos.length}) ·{' '}
          {ordem.natureza === 'DIGITAL' ? 'Digital' : 'Físico'}
        </h2>
        <table className="folha-trabalhos">
          <thead>
            <tr>
              <th>#</th>
              <th>Tipo de trabalho</th>
              <th>Cor</th>
              <th>Dentes (FDI)</th>
            </tr>
          </thead>
          {/* Um tbody por trabalho: o trabalho e as suas etapas ficam juntos na mesma página */}
          {ordem.trabalhos.map((trabalho, indice) => {
            const etapas = etapasDe(trabalho.id)
            return (
              <tbody key={trabalho.id} className="folha-trabalho">
                <tr>
                  <td>{indice + 1}</td>
                  <td>{trabalho.tipo_trabalho}</td>
                  <td>{trabalho.cor || '—'}</td>
                  <td>
                    {[...trabalho.dentes].sort((a, b) => a - b).join(', ') ||
                      '—'}
                  </td>
                </tr>
                {etapas.length > 0 && (
                  <tr>
                    <td colSpan={4} className="folha-etapas-celula">
                      <table className="folha-etapas">
                        <thead>
                          <tr>
                            <th>Nº</th>
                            <th>Etapa</th>
                            <th>Responsável</th>
                            <th>Concluída em</th>
                            <th>Visto</th>
                          </tr>
                        </thead>
                        <tbody>
                          {etapas.map((etapa, posicao) => (
                            <tr key={etapa.id}>
                              <td>{posicao + 1}</td>
                              <td>{etapa.name}</td>
                              <td>{etapa.collaboratorName ?? ''}</td>
                              <td>{dia(etapa.completedAt ?? null)}</td>
                              <td className="folha-visto"></td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    </td>
                  </tr>
                )}
              </tbody>
            )
          })}
        </table>
      </section>

      <section className="folha-seccao">
        <h2 className="folha-titulo">Observações</h2>
        <p className="folha-texto">{ordem.observacoes || ''}</p>
      </section>

      <footer className="folha-rodape">
        <span>
          {laboratorio.nome} · {ordem.referencia}
        </span>
        <span>Impresso a {impressoA}</span>
      </footer>
    </div>
  )
}
