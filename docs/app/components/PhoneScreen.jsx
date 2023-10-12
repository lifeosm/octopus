import { asset } from '../../lib/site.mjs'

export function PhoneScreen({ name, alt, className }) {
  const lightClass = className ? `${className} shot-light` : 'shot-light'
  const darkClass = className ? `${className} shot-dark` : 'shot-dark'

  return (
    <span className="themed-shot">
      <img className={lightClass} src={asset(`/art/${name}.webp`)} width={720} height={1565} alt={alt} />
      <img className={darkClass} src={asset(`/art/${name}-dark.webp`)} width={720} height={1565} alt={alt} />
    </span>
  )
}

export function GuideScreen({ name, alt }) {
  return <PhoneScreen name={name} alt={alt} className="guide-screenshot" />
}
