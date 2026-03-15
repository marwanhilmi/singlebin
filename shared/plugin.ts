export const name = "external-plugin"
export const version = "1.0.0"

export function greet(who: string): string {
  return `Hello ${who} from ${name}@${version}`
}
