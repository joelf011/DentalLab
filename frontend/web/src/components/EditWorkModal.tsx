import { useState } from 'react'
import type { WorkOrder } from '../data'
import { Btn, Input, Modal, Textarea } from './ui'

export interface EditableWorkMetadata {
  identificadorPaciente: string
  medico: string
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
    cor: work.cor,
    prazo: work.prazo,
    proximaConsulta: work.proximaConsulta,
    descricao: work.descricao,
  })
  const [erro, setErro] = useState('')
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
    setAGuardar(true)
    setErro('')
    try {
      await onSave(metadata)
    } catch (causa) {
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
      onClose={onClose}
      width="max-w-2xl"
    >
      <div className="space-y-5 p-6">
        {nota && <p className="text-[12px] text-[var(--muted)]">{nota}</p>}
        <div className="grid grid-cols-2 gap-4">
          <Input
            label="Identificação"
            value={metadata.identificadorPaciente}
            onChange={(value) => setField('identificadorPaciente', value)}
            placeholder="Nome, referência ou código interno"
          />
          <Input
            label="Médico responsável"
            value={metadata.medico}
            onChange={(value) => setField('medico', value)}
            required
          />
          <Input
            label="Cor"
            value={metadata.cor}
            onChange={(value) => setField('cor', value)}
            placeholder="Ex: A2"
          />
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
            <Input
              label="Prazo de entrega"
              type="date"
              value={metadata.prazo}
              onChange={(value) => setField('prazo', value)}
              required={prazoObrigatorio}
            />
          )}
          <Input
            label="Próxima consulta"
            type="date"
            value={metadata.proximaConsulta}
            onChange={(value) => setField('proximaConsulta', value)}
          />
        </div>
        <Textarea
          label="Instruções clínicas"
          value={metadata.descricao}
          onChange={(value) => setField('descricao', value)}
          rows={4}
        />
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
      </div>
    </Modal>
  )
}
