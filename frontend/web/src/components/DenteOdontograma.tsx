import { useId } from 'react'
import geometria from '../assets/odontograma.json'

type FormaDente = (typeof geometria.dentes)[keyof typeof geometria.dentes]
const formas: Partial<Record<number, FormaDente>> = geometria.dentes

interface DenteOdontogramaProps {
  numero: number
  selecionado: boolean
  onClick?: () => void
  laboratorio?: boolean
}

export default function DenteOdontograma({
  numero,
  selecionado,
  onClick,
  laboratorio = false,
}: DenteOdontogramaProps) {
  const id = useId()
  const forma = formas[numero]
  if (!forma) return null

  const inferior = numero >= 30
  const nome = `Dente ${numero}${selecionado ? ', selecionado' : ''}`
  const cores = selecionado
    ? geometria.cores.selecionado
    : geometria.cores.normal
  const coroa = selecionado && laboratorio ? '#C9A227' : cores.coroa
  const contorno = selecionado && laboratorio ? '#D4AF37' : cores.contorno

  const classe =
    'group flex flex-1 min-w-0 max-w-11 flex-col items-center gap-1 rounded-lg px-0.5 py-1'
  const corNumero = selecionado
    ? 'text-[#8A6F14]'
    : laboratorio
      ? 'text-[#6B7280] group-hover:text-[#C9A227]'
      : 'text-[#64748B] group-hover:text-[#1F2937]'
  const desenho = (
    <>
      <span
        className={`${inferior ? 'order-last' : ''} ${corNumero} text-[11px] font-mono font-semibold leading-none transition-colors`}
      >
        {numero}
      </span>
      <svg
        viewBox={`0 0 ${geometria.largura} ${geometria.altura}`}
        className="h-20 w-full sm:h-24"
        aria-hidden="true"
      >
        <defs>
          <clipPath id={`${id}-raiz`}>
            <path d={forma.contorno} />
          </clipPath>
          <clipPath id={`${id}-coroa`}>
            <path d={forma.coroa} />
          </clipPath>
        </defs>
        <path
          d={forma.contorno}
          fill={cores.raiz}
          stroke={contorno}
          strokeWidth="1.02"
          strokeLinejoin="round"
          className="transition-colors"
        />
        <path
          d={forma.detalheRaiz}
          clipPath={`url(#${id}-raiz)`}
          fill="none"
          stroke={cores.detalhe}
          strokeWidth="0.85"
          strokeLinecap="round"
          opacity="0.53"
        />
        <path
          d={forma.coroa}
          fill={coroa}
          stroke={contorno}
          strokeWidth="1.02"
          strokeLinejoin="round"
          className="transition-colors"
        />
        <path
          d={forma.detalheCoroa}
          clipPath={`url(#${id}-coroa)`}
          fill="none"
          stroke={cores.detalhe}
          strokeWidth="0.9"
          strokeLinecap="round"
          opacity="0.65"
        />
        {selecionado && onClick && (
          <g transform={`translate(${forma.marca.join(' ')})`}>
            <circle r="7" fill="#FFFFFF" />
            <path
              d="M-3.5 0 L-1 2.5 L3.7 -2.8"
              fill="none"
              stroke={geometria.cores.marca}
              strokeWidth="1.8"
              strokeLinecap="round"
              strokeLinejoin="round"
            />
          </g>
        )}
      </svg>
    </>
  )

  if (onClick) {
    return (
      <button
        type="button"
        onClick={onClick}
        aria-pressed={selecionado}
        aria-label={nome}
        className={`${classe} transition-colors hover:bg-[#F7F2E7] focus-visible:bg-[#F7F2E7] focus-visible:outline-2 focus-visible:outline-[#C9A227] dark-tooth-hover`}
      >
        {desenho}
      </button>
    )
  }

  return (
    <span
      role="img"
      aria-label={nome}
      title={laboratorio ? nome : undefined}
      className={`${classe} ${laboratorio ? 'transition-colors hover:bg-[#C9A227]/20 dark-tooth-hover' : ''}`}
    >
      {desenho}
    </span>
  )
}
