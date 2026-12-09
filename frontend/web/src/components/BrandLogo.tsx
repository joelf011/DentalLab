import logo from '../assets/Logo.svg'

export default function BrandLogo({
  width = 168,
  className = '',
}: {
  width?: number
  className?: string
}) {
  return (
    <img
      src={logo}
      alt="Laboratório Catarina Domingos"
      width={width}
      style={{
        width,
        maxWidth: '100%',
        height: 'auto',
        flexShrink: 0,
        display: 'block',
      }}
      className={className}
    />
  )
}
