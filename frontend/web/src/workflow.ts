import type { User, WorkOrder, WorkOrderStep } from './data'

// Regras da produção usadas pelo detalhe do trabalho e pela conclusão de etapas.

export type StepTransitionAction = 'advance' | 'clinic' | 'standby'
export type StepTransition = {
  action: StepTransitionAction
}

export type TransitionAssignment = 'free' | 'self' | 'other'

export type StepSequence = {
  current?: WorkOrderStep
  next?: WorkOrderStep
}

// A etapa atual (em execução, em espera ou a primeira por iniciar) e a seguinte
export function getSequentialSteps(work: WorkOrder): StepSequence {
  const steps = work.steps ?? []
  const current =
    steps.find((step) => step.status === 'em_execucao') ??
    steps.find((step) => step.status === 'standby') ??
    steps.find((step) => step.status === 'nao_iniciado')

  const currentIndex = current
    ? steps.findIndex((step) => step.id === current.id)
    : -1
  const next = currentIndex >= 0 ? steps[currentIndex + 1] : undefined

  return { current, next }
}

// Concluir a etapa atual: o Administrador pode sempre; o colaborador, só a sua
export function podeConcluirEtapa(work: WorkOrder, user: User): boolean {
  if (user.role === 'admin') return true
  return work.responsavelId === user.id
}

// Assumir: o trabalho não está concluído e a etapa atual não é de ninguém
export function podeAssumirTrabalho(work: WorkOrder): boolean {
  return work.status !== 'concluido' && !work.responsavelId
}
