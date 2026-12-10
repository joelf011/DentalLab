import { useState, type FormEvent } from 'react'
import type { Cliente } from '../data'
import { pedido } from '../api'
import { paraCliente, type ClienteApi } from '../conversoes'
import { Erro, useFormulario } from '../formularios'
import { Modal } from './ui'

interface Props {
  kind: 'client'
  value?: Cliente
  onSaved: (value: Cliente) => void
  onClose: () => void
}

// Os nomes dos campos são os da API, para os erros dela aparecerem no campo certo
const campos = [
  ['nome', 'Nome da clínica / consultório'],
  ['nif', 'NIF'],
  ['email', 'E-mail'],
  ['telefone', 'Telefone'],
  ['morada_faturacao', 'Morada de faturação'],
]

export default function EntityEditor(props: Props) {
  const inicial: Record<string, string> = {
    nome: props.value?.name ?? '',
    nif: props.value?.nif ?? '',
    email: props.value?.email ?? '',
    telefone: props.value?.phone ?? '',
    morada_faturacao: props.value?.address ?? '',
  }
  const [valores, setValores] = useState(inicial)
  const { erros, setErros, ocupado, executar } = useFormulario()

  // Confirma os campos antes de enviar (as mesmas regras da API)
  function validar(dados: Record<string, string>) {
    const problemas: Record<string, string> = {}
    if (!dados.nome || dados.nome.length > 150)
      problemas.nome = 'Indique um nome com 1 a 150 caracteres.'
    if (!/^[0-9]{9}$/.test(dados.nif))
      problemas.nif = 'O NIF tem de ter 9 algarismos.'
    if (dados.email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(dados.email))
      problemas.email = 'Indique um e-mail válido.'
    if (dados.email.length > 254) problemas.email = 'E-mail demasiado longo.'
    if (dados.telefone.length > 20)
      problemas.telefone = 'O telefone tem no máximo 20 caracteres.'
    if (dados.morada_faturacao.length > 255)
      problemas.morada_faturacao = 'A morada tem no máximo 255 caracteres.'
    // A API não apaga um campo já preenchido: só o troca por outro valor
    if (props.value)
      for (const [chave] of campos)
        if (inicial[chave] && !dados[chave])
          problemas[chave] = 'Este campo não pode ficar vazio.'
    return problemas
  }

  function submit(event: FormEvent) {
    event.preventDefault()
    const dados: Record<string, string> = {}
    for (const [chave] of campos) dados[chave] = valores[chave].trim()
    const problemas = validar(dados)
    if (Object.keys(problemas).length) {
      setErros(problemas)
      return
    }
    // Só vão os campos preenchidos; ao editar, só os que mudaram
    const corpo: Record<string, string> = {}
    for (const [chave] of campos)
      if (dados[chave] && dados[chave] !== inicial[chave])
        corpo[chave] = dados[chave]
    if (props.value && !Object.keys(corpo).length) {
      props.onClose()
      return
    }
    executar(async () => {
      let id = props.value?.id
      if (id) await pedido('PATCH', '/clientes/' + id, corpo)
      else
        id = String(
          (await pedido<{ id: number }>('POST', '/clientes', corpo)).id,
        )
      const cliente = await pedido<ClienteApi>('GET', '/clientes/' + id)
      props.onSaved(paraCliente(cliente))
    })
  }

  return (
    <Modal
      title={props.value ? 'Editar cliente' : 'Novo cliente'}
      onClose={props.onClose}
    >
      <form onSubmit={submit} noValidate className="p-5 space-y-4">
        {campos.map(([chave, rotulo]) => (
          <label key={chave} className="block text-[12px] text-[var(--ink)]">
            <span className="block mb-2 font-medium">
              {rotulo}
              {chave === 'nome' || chave === 'nif' ? ' *' : ''}
            </span>
            <input
              autoFocus={chave === 'nome'}
              type={
                chave === 'email'
                  ? 'email'
                  : chave === 'telefone'
                    ? 'tel'
                    : 'text'
              }
              inputMode={chave === 'nif' ? 'numeric' : undefined}
              value={valores[chave]}
              onChange={(e) =>
                setValores((anterior) => ({
                  ...anterior,
                  [chave]: e.target.value,
                }))
              }
              aria-invalid={Boolean(erros[chave])}
              className="w-full min-h-11 px-3 py-2 rounded-lg border border-[var(--line)] bg-[var(--surface)] text-[var(--ink)] focus:outline-2 focus:outline-[var(--gold)]"
            />
            <Erro texto={erros[chave]} />
          </label>
        ))}
        {!props.value && (
          <p className="text-[12px] text-[var(--muted)]">
            O cliente criado pela administração fica ativo.
          </p>
        )}
        <Erro texto={erros.geral} />
        <div className="flex justify-end gap-3 pt-2">
          <button
            type="button"
            onClick={props.onClose}
            className="min-h-11 px-4 text-[var(--muted)]"
          >
            Cancelar
          </button>
          <button
            type="submit"
            disabled={ocupado}
            className="min-h-11 px-5 rounded-lg bg-[var(--gold)] text-[#181B20] font-semibold text-[13px] disabled:opacity-50"
          >
            {ocupado
              ? 'A guardar...'
              : props.value
                ? 'Guardar alterações'
                : 'Criar'}
          </button>
        </div>
      </form>
    </Modal>
  )
}
