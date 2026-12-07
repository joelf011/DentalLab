// Passa as respostas da API para os tipos que os ecrãs do site já usam (data.ts).
// Os nomes dos campos da API são os das colunas da base de dados (ver <URL_API>/docs).
import type {
  Cliente,
  Colaborador,
  StepStatus,
  User,
  UserRole,
  WorkOrder,
  WorkOrderStep,
  WorkStatus,
  WorkType,
} from './data'

// ─── O que a API devolve ──────────────────────────────────────────────────────

// Quem está ligado (POST /sessao e GET /sessao)
export interface UtilizadorSessaoApi {
  id: number
  nome: string
  cargo: string // Administrador | Colaborador | Cliente
  cliente_id: number | null
  email: string
  password_temporaria: boolean
}

// Uma clínica (GET /clientes)
export interface ClienteApi {
  id: number
  nome: string
  nif: string
  morada_faturacao: string | null
  email: string | null
  telefone: string | null
  ativo: boolean
  criado_em: string
  estado: 'Ativo' | 'A aguardar validação' | 'Suspenso'
  trabalhos_ativos: number
}

// Uma conta de acesso (GET /utilizadores), com a carga de trabalho.
// A carga só vem nas pessoas ativas do laboratório: nas clínicas e nas contas desativadas é null.
export interface UtilizadorApi {
  id: number
  nome: string
  email: string
  cargo: string
  cargo_id: number
  cliente: string | null
  cliente_id: number | null
  password_temporaria: boolean
  ativo: boolean
  aprovado_por: number | null
  data_aprovacao: string | null
  criado_em: string
  ausente: boolean // férias, baixa: não recebe etapas novas
  etapas_em_curso: number | null // etapas que assumiu e ainda não concluiu
  trabalhos_por_acabar: number | null // trabalhos com etapas suas por concluir
  etapas_concluidas_mes: number | null
  disponibilidade: 'Disponível' | 'Ocupado' | 'Ausente' | null
}

// Um cargo (GET /cargos): Administrador, Colaborador ou Cliente
export interface CargoApi {
  id: number
  designacao: string
}

// Uma linha do Registo de Atividades (GET /auditoria). Escreve-a o trigger da BD em cada alteração.
export interface AtividadeApi {
  id: number
  data_hora: string
  utilizador_id: number | null // null: feito sem sessão (ex.: registo de uma clínica)
  autor: string | null
  cargo_autor: string | null
  acao: 'INSERT' | 'UPDATE' | 'DELETE'
  entidade_afetada: string // a tabela alterada
  id_entidade_afetada: number | null
  descricao: string // já em português
  valores_anteriores: Record<string, unknown> | null
  valores_posteriores: Record<string, unknown> | null
  tipo_acao: 'Criação' | 'Atualização' | 'Eliminação' | 'Estado' | 'Reabertura'
}

// Uma página do Registo de Atividades (GET /auditoria?pagina=1&tamanho=50)
export interface PaginaAtividadesApi {
  pagina: number
  tamanho_pagina: number
  total: number // linhas com estes filtros, em todas as páginas
  itens: AtividadeApi[]
}

// Um tipo de trabalho (GET /tipos-trabalho)
export interface TipoTrabalhoApi {
  id: number
  nome: string
  descricao: string | null
  ativo: boolean
}

// Uma etapa da produção de um trabalho
export interface EtapaTrabalhoApi {
  id: number
  trabalho_id: number
  nome: string
  ordem: number
  responsavel_id: number | null
  responsavel: string | null
  data_inicio: string | null
  data_conclusao: string | null
  estado: 'Por iniciar' | 'Em curso' | 'Concluída'
  ordem_trabalho_id: number
}

// Situação do prazo de entrega, calculada na BD: Urgente até 2 dias, Próximo até 7.
// null: a ordem ainda não tem prazo, ou já acabou.
export type SituacaoPrazo =
  'Atrasado' | 'Urgente' | 'Próximo' | 'No prazo' | null

// Um trabalho como o laboratório o vê (GET /trabalhos), com os dados da ordem e as etapas
export interface TrabalhoApi {
  id: number
  ordem_trabalho_id: number
  tipo_trabalho: string
  natureza: 'FISICO' | 'DIGITAL'
  cor: string | null
  dentes: number[]
  etapa_atual: string | null
  cliente: string
  nome_paciente: string | null
  estado_ordem: string
  prazo_entrega: string | null
  cliente_id: number
  nome_medico_responsavel: string
  sexo_paciente: 'M' | 'F' | null
  idade_paciente: number | null
  data_proxima_consulta: string | null
  observacoes: string | null
  criado_por: string
  data_criacao: string
  referencia: string // LCD-2026-0001
  dias_para_prazo: number | null
  situacao_prazo: SituacaoPrazo
  ordem_aberta: boolean
  responsavel_atual_id: number | null // quem tem a etapa atual (null: está disponível)
  responsavel_atual: string | null
  etapas: EtapaTrabalhoApi[]
}

// Um trabalho dentro de uma ordem (GET /ordens). Sem as etapas de produção (são internas do laboratório).
export interface TrabalhoDaOrdemApi {
  id: number
  tipo_trabalho: string
  natureza: 'FISICO' | 'DIGITAL'
  cor: string | null
  dentes: number[]
}

// Uma ordem de trabalho (GET /ordens), com os seus trabalhos
export interface OrdemApi {
  id: number
  cliente: string
  criado_por: string
  aceite_por: string | null
  estado: string
  nome_medico_responsavel: string
  nome_paciente: string | null
  sexo_paciente: 'M' | 'F' | null
  idade_paciente: number | null
  data_proxima_consulta: string | null
  observacoes: string | null
  prazo_entrega: string | null
  data_criacao: string
  data_aceitacao: string | null
  data_inicio: string | null
  data_conclusao: string | null
  data_entrega: string | null
  motivo_espera: string | null
  motivo_rejeicao: string | null
  cliente_id: number
  estado_ordem_id: number
  referencia: string // LCD-2026-0001
  estado_cliente: 'Iniciar' | 'Processamento' | 'Concluído' | 'Rejeitado'
  dias_para_prazo: number | null
  situacao_prazo: SituacaoPrazo
  trabalhos: TrabalhoDaOrdemApi[]
}

// Um comentário da conversa de uma ordem (GET /ordens/:id/comentarios)
// ou uma nota interna de um trabalho (GET /trabalhos/:id/notas)
export interface ComentarioApi {
  id: number
  ordem_trabalho_id: number | null
  trabalho_id: number | null
  utilizador_id: number
  autor: string
  cargo_autor: string // Administrador | Colaborador | Cliente
  conteudo: string
  data_criacao: string
  data_edicao: string | null
  da_clinica: boolean // true: escrito pela clínica; false: pelo laboratório
}

// Uma notificação de quem está ligado (GET /notificacoes). Criam-se sozinhas na BD.
export interface NotificacaoApi {
  id: number
  ordem_trabalho_id: number | null
  trabalho_id: number | null
  mensagem: string
  data_criacao: string
  data_leitura: string | null
  lida: boolean
}

// ─── Conversões ───────────────────────────────────────────────────────────────

// O cargo da base de dados para o perfil do site
export function paraPerfil(cargo: string): UserRole {
  if (cargo === 'Administrador') return 'admin'
  if (cargo === 'Cliente') return 'clinica'
  return 'colaborador'
}

// Quem está ligado
export function paraUser(utilizador: UtilizadorSessaoApi): User {
  return {
    id: String(utilizador.id),
    name: utilizador.nome,
    email: utilizador.email,
    role: paraPerfil(utilizador.cargo),
  }
}

// O estado da ordem (base de dados) para o estado do site.
// O site ainda não tem "Rejeitado" nem "Entregue": aparecem como fechados (Concluído).
export function paraEstadoTrabalho(estado: string): WorkStatus {
  switch (estado) {
    case 'Em avaliação':
      return 'por_receber'
    case 'Por iniciar':
      return 'encaminhado'
    case 'Em processamento':
      return 'em_producao'
    case 'Em espera':
      return 'em_standby'
    case 'Em prova':
      return 'aguarda_aprovacao'
    default:
      return 'concluido'
  }
}

// O estado de uma etapa
function paraEstadoEtapa(estado: EtapaTrabalhoApi['estado']): StepStatus {
  if (estado === 'Em curso') return 'em_execucao'
  if (estado === 'Concluída') return 'concluida'
  return 'nao_iniciado'
}

function paraEtapa(etapa: EtapaTrabalhoApi): WorkOrderStep {
  return {
    id: String(etapa.id),
    stepId: String(etapa.id),
    name: etapa.nome,
    status: paraEstadoEtapa(etapa.estado),
    collaboratorId: etapa.responsavel_id
      ? String(etapa.responsavel_id)
      : undefined,
    collaboratorName: etapa.responsavel ?? undefined,
    startedAt: etapa.data_inicio ?? undefined,
    completedAt: etapa.data_conclusao ?? undefined,
  }
}

// Um trabalho do laboratório (GET /trabalhos ou GET /trabalhos/:id)
export function paraWorkOrder(trabalho: TrabalhoApi): WorkOrder {
  return {
    id: String(trabalho.id),
    ref: trabalho.referencia,
    clienteId: String(trabalho.cliente_id),
    clienteName: trabalho.cliente,
    medico: trabalho.nome_medico_responsavel,
    requisitadoPor: trabalho.criado_por,
    identificadorPaciente: trabalho.nome_paciente ?? '',
    sexo: trabalho.sexo_paciente ?? '',
    idade: trabalho.idade_paciente,
    tipoId: '',
    tipoName: trabalho.tipo_trabalho,
    natureza: trabalho.natureza === 'DIGITAL' ? 'digital' : 'fisico',
    material: '',
    cor: trabalho.cor ?? '',
    proximaConsulta: trabalho.data_proxima_consulta ?? '',
    prazo: trabalho.prazo_entrega ?? '',
    status: paraEstadoTrabalho(trabalho.estado_ordem),
    etapaAtual: trabalho.etapa_atual ?? '',
    responsavelId: trabalho.responsavel_atual_id
      ? String(trabalho.responsavel_atual_id)
      : undefined,
    responsavelName: trabalho.responsavel_atual ?? undefined,
    dentes: trabalho.dentes,
    descricao: trabalho.observacoes ?? '',
    criadoEm: trabalho.data_criacao,
    processId: '',
    steps: trabalho.etapas.map(paraEtapa),
  }
}

// Uma ordem (GET /ordens ou GET /ordens/:id): um WorkOrder por cada trabalho, sem etapas
// (a clínica não vê as etapas de produção)
export function paraWorkOrders(ordem: OrdemApi): WorkOrder[] {
  return ordem.trabalhos.map((trabalho) => ({
    id: String(trabalho.id),
    ref: ordem.referencia,
    clienteId: String(ordem.cliente_id),
    clienteName: ordem.cliente,
    medico: ordem.nome_medico_responsavel,
    requisitadoPor: ordem.criado_por,
    identificadorPaciente: ordem.nome_paciente ?? '',
    sexo: ordem.sexo_paciente ?? '',
    idade: ordem.idade_paciente,
    tipoId: '',
    tipoName: trabalho.tipo_trabalho,
    natureza: trabalho.natureza === 'DIGITAL' ? 'digital' : 'fisico',
    material: '',
    cor: trabalho.cor ?? '',
    proximaConsulta: ordem.data_proxima_consulta ?? '',
    prazo: ordem.prazo_entrega ?? '',
    status: paraEstadoTrabalho(ordem.estado),
    etapaAtual: '',
    dentes: trabalho.dentes,
    descricao: ordem.observacoes ?? '',
    criadoEm: ordem.data_criacao,
    processId: '',
    steps: [],
  }))
}

// Uma clínica
export function paraCliente(cliente: ClienteApi): Cliente {
  return {
    id: String(cliente.id),
    name: cliente.nome,
    nif: cliente.nif,
    email: cliente.email ?? '',
    phone: cliente.telefone ?? '',
    address: cliente.morada_faturacao ?? '',
    status:
      cliente.estado === 'Suspenso'
        ? 'suspenso'
        : cliente.estado === 'A aguardar validação'
          ? 'aguarda_validacao'
          : 'ativo',
    activeWorks: cliente.trabalhos_ativos,
    registeredAt: cliente.criado_em,
  }
}

// Uma pessoa do laboratório, com a carga de trabalho (vista vw_carga_colaborador)
export function paraColaborador(utilizador: UtilizadorApi): Colaborador {
  return {
    id: String(utilizador.id),
    name: utilizador.nome,
    email: utilizador.email,
    role: paraPerfil(utilizador.cargo),
    status:
      utilizador.disponibilidade === 'Ausente'
        ? 'ausente'
        : utilizador.disponibilidade === 'Ocupado'
          ? 'ocupado'
          : 'disponivel',
    activeWorks: utilizador.trabalhos_por_acabar ?? 0,
    completedThisMonth: utilizador.etapas_concluidas_mes ?? 0,
    joinedAt: utilizador.criado_em,
    // Os ecrãs só usam o deletedAt para saber se a conta foi desativada
    // (a API não guarda a data da desativação)
    deletedAt: utilizador.ativo ? undefined : utilizador.criado_em,
  }
}

// Um tipo de trabalho. A natureza do tipo ainda não vem da API: fica "físico".
export function paraWorkType(tipo: TipoTrabalhoApi): WorkType {
  return {
    id: String(tipo.id),
    name: tipo.nome,
    nature: 'fisico',
  }
}
