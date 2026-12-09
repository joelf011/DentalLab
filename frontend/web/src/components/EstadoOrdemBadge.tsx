import { coresDoEstado, textoDoEstado } from '../estados'

// Etiqueta com o estado de uma ordem, igual à EtiquetaEstado da app.
// paraClinica: o estado resumido que a clínica vê (Iniciar, Processamento, Concluído).
//
// Exemplo: <EstadoOrdemBadge estado={ordem.estado} paraClinica />
export default function EstadoOrdemBadge({
  estado,
  paraClinica = false,
}: {
  estado: string
  paraClinica?: boolean
}) {
  const cores = coresDoEstado(estado, paraClinica)
  return (
    <span
      className={`inline-flex items-center gap-1.5 px-2.5 py-1 text-[11px] font-mono font-medium rounded-md whitespace-nowrap ${cores.texto} ${cores.fundo}`}
    >
      <span
        className={`w-1.5 h-1.5 rounded-full flex-shrink-0 ${cores.ponto}`}
      />
      {textoDoEstado(estado, paraClinica)}
    </span>
  )
}
