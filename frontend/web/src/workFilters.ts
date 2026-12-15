// Filtros partilhados pelas Encomendas (Administrador) e pelo painel do colaborador.

export type DeadlineFilter = '' | 'urgente' | 'proximo' | 'atrasado'

export const DEADLINE_OPTIONS = [
  { value: '', label: 'Todos os prazos' },
  { value: 'urgente', label: 'Urgentes' },
  { value: 'proximo', label: 'Próximos' },
  { value: 'atrasado', label: 'Atrasados' },
] as const

// Encomendas fechadas: já não têm prazo a cumprir
const FECHADAS = ['Concluído', 'Entregue', 'Rejeitado']

// Texto sem acentos e em minúsculas, para a pesquisa: "Clínica" → "clinica"
export function semAcentos(texto: string) {
  return texto.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase()
}

// O filtro de prazo: só conta encomendas abertas e com prazo.
// Os dias vêm da API (diasParaPrazo, calculados na BD no dia de Portugal);
// se não vierem, calculam-se aqui.
export function matchesDeadline(
  work: { prazo?: string; diasParaPrazo?: number | null; estadoOrdem?: string },
  filter: DeadlineFilter,
): boolean {
  if (!filter) return true
  if (!work.prazo || FECHADAS.includes(work.estadoOrdem ?? '')) return false

  const dias =
    work.diasParaPrazo ??
    Math.ceil((new Date(work.prazo).getTime() - Date.now()) / 86400000)

  switch (filter) {
    case 'urgente':
      return dias >= 0 && dias <= 2
    case 'proximo':
      return dias >= 0 && dias <= 7
    case 'atrasado':
      return dias < 0
    default:
      return true
  }
}
