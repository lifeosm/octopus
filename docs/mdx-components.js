import { GuideScreen } from './app/components/PhoneScreen'

export function useMDXComponents(components) {
  return {
    ...components,
    GuideScreen,
  }
}
