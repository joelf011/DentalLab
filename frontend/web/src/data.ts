// ─── Types ────────────────────────────────────────────────────────────────────
// Os tipos que os ecrãs usam. Os dados vêm da API e são convertidos em conversoes.ts.

export type UserRole = 'admin' | 'colaborador' | 'clinica'
export type WorkStatus =
  | 'por_receber'
  | 'em_producao'
  | 'em_standby'
  | 'concluido'
  | 'aguarda_aprovacao'
  | 'encaminhado'
export type WorkNature = 'fisico' | 'digital'
export type StepStatus =
  'nao_iniciado' | 'em_execucao' | 'concluida' | 'standby' | 'cancelada'
export type ClientStatus = 'ativo' | 'suspenso' | 'aguarda_validacao'
export type ColabStatus = 'disponivel' | 'ocupado' | 'ausente'

export interface User {
  id: string
  name: string
  email: string
  role: UserRole
  avatar?: string
  passwordTemporaria?: boolean // entrou com uma palavra-passe temporária: tem de a mudar
}

export interface WorkType {
  id: string
  name: string
  processId?: string
}

export interface WorkOrderStep {
  id: string
  stepId: string
  name: string
  status: StepStatus
  collaboratorId?: string
  collaboratorName?: string
  startedAt?: string
  completedAt?: string
  notes?: string
  standbyReason?: string
}

export interface WorkOrder {
  id: string
  ref: string
  clienteId: string
  clienteName: string
  medico: string
  requisitadoPor: string
  identificadorPaciente: string
  sexo: 'M' | 'F' | '' // '' = não indicado
  idade: number | null
  tipoId: string
  tipoName: string
  natureza: WorkNature
  material: string
  cor: string
  proximaConsulta: string
  prazo: string
  status: WorkStatus
  etapaAtual: string
  responsavelId?: string
  responsavelName?: string
  dentes: number[]
  descricao: string
  criadoEm: string
  processId: string
  steps: WorkOrderStep[]
  // Vindos da API: a ordem a que o trabalho pertence e o estado dela, tal como está na BD
  // (o status acima junta "Concluído", "Entregue" e "Rejeitado")
  ordemId?: string
  estadoOrdem?: string
  // dias até ao prazo, calculados pela BD com o dia de Portugal (negativo: atrasado; null: sem prazo)
  diasParaPrazo?: number | null
}

export interface TimelineEvent {
  visibility?: 'interna' | 'cliente'
  id: string
  workId: string
  type:
    | 'criado'
    | 'aceite'
    | 'prazo_definido'
    | 'etapa_iniciada'
    | 'nota_adicionada'
    | 'etapa_concluida'
    | 'encaminhado'
    | 'standby'
    | 'retomado'
    | 'concluido'
  description: string
  actor: string
  date: string
}

export interface InternalNote {
  authorRole?: 'clinica' | 'laboratorio'
  id: string
  workId: string
  content: string
  author: string
  date: string
  visibility: 'interna' | 'cliente'
}

export interface Cliente {
  id: string
  name: string
  nif: string
  email: string
  phone: string
  address: string
  status: ClientStatus
  activeWorks: number
  registeredAt: string
}

export interface Colaborador {
  id: string
  name: string
  email: string
  role: UserRole
  status: ColabStatus
  activeWorks: number
  completedThisMonth: number
  joinedAt: string
  deletedAt?: string
}
