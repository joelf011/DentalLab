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

// A etapa em que o trabalho está: a primeira que ainda não foi concluída
export function etapaAtual(work: WorkOrder): WorkOrderStep | undefined {
  return work.steps.find((etapa) => etapa.status !== 'concluida')
}

// A ordem está em produção: as etapas podem ser assumidas, iniciadas e concluídas.
// A prova clínica não pára a produção: com a ordem "Em prova", quem inicia ou conclui
// uma etapa põe a ordem outra vez "Em processamento" (trigger T7 da BD).
export function emProducao(work: WorkOrder): boolean {
  return (
    work.estadoOrdem === 'Por iniciar' ||
    work.estadoOrdem === 'Em processamento' ||
    work.estadoOrdem === 'Em prova'
  )
}

// O standby só se pode pôr fora da prova (da prova, a BD só deixa voltar a "Em processamento")
export function podeStandby(work: WorkOrder): boolean {
  return work.estadoOrdem !== 'Em prova'
}

// Disponível: em produção e a etapa atual ainda não é de ninguém
export function estaDisponivel(work: WorkOrder): boolean {
  const etapa = etapaAtual(work)
  return emProducao(work) && !!etapa && !etapa.collaboratorId
}

// A etapa atual é de quem entrou (assumida ou atribuída a ele)
export function eMeu(work: WorkOrder, user: User): boolean {
  return etapaAtual(work)?.collaboratorId === user.id
}

// Ao retomar um trabalho em espera, a ordem volta a "Em processamento"
// se alguma etapa já começou; senão volta a "Por iniciar" (a BD só aceita estes dois).
export function estadoAoRetomar(work: WorkOrder): string {
  return work.steps.some((etapa) => etapa.startedAt)
    ? 'Em processamento'
    : 'Por iniciar'
}

// Concluir a etapa atual: o Administrador pode sempre; o colaborador, só a sua
export function podeConcluirEtapa(work: WorkOrder, user: User): boolean {
  if (user.role === 'admin') return true
  return work.responsavelId === user.id
}
