// Os estados de uma ordem de trabalho: os mesmos da base de dados (tabela estado_ordem),
// da API e da app (widget_etiqueta_estado.dart). O estado que vem da API usa-se tal como vem.
//
// O laboratório vê os 8 estados; a clínica vê-os resumidos em 3 (mais "Rejeitado"):
//   Iniciar        = Em avaliação, Por iniciar
//   Processamento  = Em processamento, Em espera, Em prova
//   Concluído      = Concluído, Entregue
//
// Exemplo: <EstadoOrdemBadge estado="Em prova" paraClinica />  →  "Processamento", a azul

export const ESTADOS_ORDEM = [
  'Em avaliação',
  'Rejeitado',
  'Por iniciar',
  'Em processamento',
  'Em espera',
  'Em prova',
  'Concluído',
  'Entregue',
] as const

export type EstadoOrdem = (typeof ESTADOS_ORDEM)[number]

export const ESTADOS_CLINICA = [
  'Iniciar',
  'Processamento',
  'Concluído',
  'Rejeitado',
] as const

export type EstadoClinica = (typeof ESTADOS_CLINICA)[number]

// O estado resumido que a clínica vê (igual à coluna estado_cliente da vw_ordem_trabalho)
export function estadoClinica(estado: string): EstadoClinica {
  switch (estado) {
    case 'Em avaliação':
    case 'Por iniciar':
      return 'Iniciar'
    case 'Em processamento':
    case 'Em espera':
    case 'Em prova':
      return 'Processamento'
    case 'Concluído':
    case 'Entregue':
      return 'Concluído'
    default:
      return 'Rejeitado'
  }
}

// O texto a mostrar: o estado da BD para o laboratório, o resumido para a clínica
export function textoDoEstado(estado: string, paraClinica = false): string {
  return paraClinica ? estadoClinica(estado) : estado
}

// Grupos de cor, iguais aos da app (cores_app.dart):
//   dourado: Em avaliação, Por iniciar, Em prova  ·  clínica: Iniciar
//   azul:    Em processamento                     ·  clínica: Processamento
//   laranja: Em espera
//   verde:   Concluído, Entregue                  ·  clínica: Concluído
//   vermelho: Rejeitado                           ·  clínica: Rejeitado
export type GrupoCor = 'dourado' | 'azul' | 'laranja' | 'verde' | 'vermelho'

export function grupoDeCor(estado: string, paraClinica = false): GrupoCor {
  if (paraClinica) {
    switch (estadoClinica(estado)) {
      case 'Iniciar':
        return 'dourado'
      case 'Processamento':
        return 'azul'
      case 'Concluído':
        return 'verde'
      default:
        return 'vermelho'
    }
  }
  switch (estado) {
    case 'Em processamento':
      return 'azul'
    case 'Em espera':
      return 'laranja'
    case 'Concluído':
    case 'Entregue':
      return 'verde'
    case 'Rejeitado':
      return 'vermelho'
    default:
      return 'dourado' // Em avaliação, Por iniciar, Em prova
  }
}

// As classes (Tailwind) de cada grupo: texto, fundo e o ponto.
// Usam as cores do tema do site, para funcionarem também no modo escuro.
export const CORES_ESTADO: Record<
  GrupoCor,
  { texto: string; fundo: string; ponto: string; barra: string }
> = {
  dourado: {
    texto: 'text-[var(--gold-ink)]',
    fundo: 'bg-[var(--gold-soft)]',
    ponto: 'bg-[var(--gold-ink)]',
    barra: 'bg-[#C9A227]',
  },
  azul: {
    texto: 'text-[var(--badge-process-text)]',
    fundo: 'bg-[var(--badge-process-bg)]',
    ponto: 'bg-[var(--badge-process-text)]',
    barra: 'bg-[#1D4ED8]',
  },
  laranja: {
    texto: 'text-[var(--badge-standby-text)]',
    fundo: 'bg-[var(--badge-standby-bg)] dark-warning-badge',
    ponto: 'bg-[var(--badge-standby-text)] dark-warning-dot',
    barra: 'bg-[#B45309] dark-warning-dot',
  },
  verde: {
    texto: 'text-[var(--badge-success-text)]',
    fundo: 'bg-[var(--badge-success-bg)]',
    ponto: 'bg-[var(--badge-success-text)]',
    barra: 'bg-emerald-500',
  },
  vermelho: {
    texto: 'text-red-800',
    fundo: 'bg-red-50 dark-error-badge',
    ponto: 'bg-red-500 dark-error-dot',
    barra: 'bg-red-500 dark-error-dot',
  },
}

export function coresDoEstado(estado: string, paraClinica = false) {
  return CORES_ESTADO[grupoDeCor(estado, paraClinica)]
}

// Estados em que a ordem já acabou (não conta para prazos nem para "em curso")
export function ordemFechada(estado: string) {
  return (
    estado === 'Concluído' || estado === 'Entregue' || estado === 'Rejeitado'
  )
}

// Os estados para onde o laboratório pode mudar uma ordem, a partir do estado em que está.
// São as mesmas regras do pr_mudar_estado_ordem (a BD recusa as outras com erro 409).
// "Em avaliação" não está aqui: aceita-se (POST /ordens/:id/aceitar) ou rejeita-se.
export const PROXIMOS_ESTADOS: Partial<Record<EstadoOrdem, EstadoOrdem[]>> = {
  'Por iniciar': ['Em processamento', 'Em espera'],
  'Em processamento': ['Em espera', 'Em prova', 'Concluído'],
  'Em espera': ['Por iniciar', 'Em processamento'],
  'Em prova': ['Em processamento'],
  Concluído: ['Entregue'],
}

// Estados que obrigam a indicar o motivo
export const ESTADOS_COM_MOTIVO: readonly string[] = ['Em espera', 'Rejeitado']

// A percentagem que a clínica vê: as etapas já concluídas, somando todos os trabalhos da
// encomenda (colunas etapas_concluidas e etapas_total da vw_ordem_trabalho).
// Concluída, entregue ou rejeitada: 100.
// Exemplo: percentagemClinica({ estado: 'Em prova', etapas_concluidas: 3, etapas_total: 4 })  →  75
export function percentagemClinica(ordem: {
  estado: string
  etapas_concluidas?: number
  etapas_total?: number
}): number {
  if (['Concluído', 'Entregue', 'Rejeitado'].includes(ordem.estado)) return 100
  const total = ordem.etapas_total ?? 0
  if (total === 0) return 0
  return Math.round(((ordem.etapas_concluidas ?? 0) * 100) / total)
}
