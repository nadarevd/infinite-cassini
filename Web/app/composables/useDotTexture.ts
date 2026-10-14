/**
 * The dot texture behind the home page's white sections.
 *
 * `gutters` (the default) fades the dots in only outside the 1180px content
 * column, so wide screens get a quiet texture in their empty margins while
 * everything people read stays on plain white. `full` runs them behind the
 * content too; `off` is plain white. The other two are switchable in
 * development only, beside the hero sky switcher.
 */
export type DotTexture = 'off' | 'gutters' | 'full'
export const DOT_TEXTURE_DEFAULT: DotTexture = 'gutters'

export function useDotTexture() {
  return useState<DotTexture>('dot-texture', () => DOT_TEXTURE_DEFAULT)
}
