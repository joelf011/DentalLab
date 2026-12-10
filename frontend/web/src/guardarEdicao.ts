import { pedido } from './api'
import type { WorkOrder } from './data'
import type { EditableWorkMetadata } from './components/EditWorkModal'
function hojeIso() {
  const hoje = new Date()
  const mes = String(hoje.getMonth() + 1).padStart(2, '0')
  const dia = String(hoje.getDate()).padStart(2, '0')
  return hoje.getFullYear() + '-' + mes + '-' + dia
}

export async function guardarEdicao(
  work: WorkOrder,
  dados: EditableWorkMetadata,
) {
  if (!work.ordemId || !/^\d+$/.test(work.id)) {
    throw new Error(
      'Atualize a lista e selecione um trabalho carregado do servidor.',
    )
  }
  const medico = dados.medico.trim()
  const paciente = dados.identificadorPaciente.trim()
  const cor = dados.cor.trim()
  const instrucoes = dados.descricao.trim()

  if (work.proximaConsulta && !dados.proximaConsulta) {
    throw new Error('A próxima consulta pode mudar, mas não pode ficar vazia.')
  }
  if (dados.prazo && dados.prazo !== work.prazo && dados.prazo < hojeIso()) {
    throw new Error('O prazo de entrega tem de ser de hoje em diante.')
  }
  if (cor.length > 10) {
    throw new Error('A cor tem no máximo 10 caracteres (ex.: A2).')
  }

  const ordem: Record<string, string> = {}
  if (medico !== work.medico) ordem.nome_medico_responsavel = medico
  if (paciente !== work.identificadorPaciente) ordem.nome_paciente = paciente
  if (dados.prazo && dados.prazo !== work.prazo) {
    ordem.prazo_entrega = dados.prazo
  }
  if (dados.proximaConsulta && dados.proximaConsulta !== work.proximaConsulta) {
    ordem.data_proxima_consulta = dados.proximaConsulta
  }
  if (instrucoes !== work.descricao) ordem.observacoes = instrucoes
  // a natureza é da encomenda: muda a de todos os seus trabalhos
  if (dados.natureza !== work.natureza) {
    ordem.natureza = dados.natureza.toUpperCase()
  }

  if (Object.keys(ordem).length > 0) {
    await pedido('PATCH', `/ordens/${work.ordemId}`, ordem)
  }
  if (cor !== work.cor) {
    await pedido('PATCH', `/trabalhos/${work.id}`, { cor })
  }
}
