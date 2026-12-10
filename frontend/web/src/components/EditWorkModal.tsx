import { ErroApi } from '../api'
import { Erro } from '../formularios'
import { useState } from 'react'
import type { WorkOrder } from '../data'
import { Btn, Input, Modal, Textarea } from './ui'

export interface EditableWorkMetadata {
  identificadorPaciente: string
  medico: string
  natureza: WorkOrder['natureza']
  cor: string
  prazo: string
  proximaConsulta: string
  descricao: string
}

export default function EditWorkModal({
  work,
  onClose,
  onSave,
  nota,
}: {
  work: WorkOrder
  onClose: () => void
  // Se devolver uma Promise que falha, a mensagem do erro aparece no formulário
  onSave: (metadata: EditableWorkMetadata) => void | Promise<void>
  nota?: string
}) {
  const [metadata, setMetadata] = useState<EditableWorkMetadata>({
    identificadorPaciente: work.identificadorPaciente,
    medico: work.medico,
    natureza: work.natureza,
    cor: work.cor,
    prazo: work.prazo,
    proximaConsulta: work.proximaConsulta,
    descricao: work.descricao,
  })
  const [erro, setErro] = useState('')
  const [errosCampo, setErrosCampo] = useState<Record<string, string>>({})
  const [aGuardar, setAGuardar] = useState(false)
  const setField = <K extends keyof EditableWorkMetadata>(
    field: K,
    value: EditableWorkMetadata[K],
  ) => {
    setMetadata((previous) => ({ ...previous, [field]: value }))
    setErro('')
  }

  // "Em avaliação": o prazo só se define ao aceitar a ordem (botão Estado)
  const prazoAoAceitar = work.estadoOrdem === 'Em avaliação'
  // um prazo que já existe pode mudar, mas não ficar vazio
  const prazoObrigatorio = Boolean(work.prazo)

  async function guardar() {
    if (aGuardar) return
    if (!metadata.medico.trim() || metadata.medico.trim().length > 150) {
      setErro('Indique um médico com até 150 caracteres.')
      return
    }

    setAGuardar(true)
    setErro('')
    setErrosCampo({})
    try {
      await onSave(metadata)
    } catch (causa) {
      if (causa instanceof ErroApi) {
        setErrosCampo(
          Object.fromEntries(
            causa.detalhes.map((detalhe) => [detalhe.campo, detalhe.problema]),
          ),
        )
      }
      setErro(
        causa instanceof Error
          ? causa.message
          : 'Não foi possível guardar as alterações.',
      )
      setAGuardar(false)
    }
  }

  return (
    <Modal
      title="Editar trabalho"
      subtitle={work.ref}
      onClose={() => {
        if (!aGuardar) onClose()
      }}
      width="max-w-2xl"
    >
      <fieldset disabled={aGuardar} className="space-y-5 p-6">
        {nota && <p className="text-[12px] text-[var(--muted)]">{nota}</p>}
        <div className="grid grid-cols-2 gap-4">
          <Input
            label="Identificação"
            value={metadata.identificadorPaciente}
            onChange={(value) => setField('identificadorPaciente', value)}
            placeholder="Nome, referência ou código interno"
          />
          <Erro texto={errosCampo.nome_paciente} />
          <Input
            label="Médico responsável"
            value={metadata.medico}
            onChange={(value) => setField('medico', value)}
            required
          />
          <Erro texto={errosCampo.nome_medico_responsavel} />
          <label>
            Natureza da encomenda (vale para todos os trabalhos)
            <select
              value={metadata.natureza}
              onChange={(event) =>
                setField(
                  'natureza',
                  event.target.value as WorkOrder['natureza'],
                )
              }
            >
              <option value="fisico">Físico</option>
              <option value="digital">Digital</option>
            </select>
            <Erro texto={errosCampo.natureza} />
          </label>
          <Input
            label="Cor"
            value={metadata.cor}
            onChange={(value) => setField('cor', value)}
            placeholder="Ex: A2"
          />
          <Erro texto={errosCampo.cor} />
          {prazoAoAceitar ? (
            <div className="space-y-1">
              <p className="text-[10px] font-mono text-[var(--muted)] uppercase tracking-wider">
                Prazo de entrega
              </p>
              <p className="min-h-11 py-2 text-[12px] text-[var(--muted)]">
                Define-se ao aceitar a ordem (Estado).
              </p>
            </div>
          ) : (
            <div>
              <Input
                label="Prazo de entrega"
                type="date"
                value={metadata.prazo}
                onChange={(value) => setField('prazo', value)}
                required={prazoObrigatorio}
              />
              <Erro texto={errosCampo.prazo_entrega} />
            </div>
          )}
          <Input
            label="Próxima consulta"
            type="date"
            value={metadata.proximaConsulta}
            onChange={(value) => setField('proximaConsulta', value)}
          />
          <Erro texto={errosCampo.data_proxima_consulta} />
        </div>
        <Textarea
          label="Instruções clínicas"
          value={metadata.descricao}
          onChange={(value) => setField('descricao', value)}
          rows={4}
        />
        <Erro texto={errosCampo.observacoes} />
        {erro && (
          <p role="alert" className="text-[12px] text-red-700">
            {erro}
          </p>
        )}
        <div className="flex justify-end gap-2 border-t border-[var(--line)] pt-4">
          <Btn variant="ghost" onClick={onClose}>
            Cancelar
          </Btn>
          <Btn
            variant="primary"
            onClick={guardar}
            disabled={
              aGuardar ||
              !metadata.medico.trim() ||
              (prazoObrigatorio && !metadata.prazo)
            }
          >
            {aGuardar ? 'A guardar…' : 'Guardar alterações'}
          </Btn>
        </div>
      </fieldset>
    </Modal>
  )
}
