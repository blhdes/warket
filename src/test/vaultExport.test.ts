import { describe, expect, it } from 'vitest'
import { describeCounts } from '../lib/vaultExport'

describe('describeCounts', () => {
  it('says one of something in the singular', () => {
    expect(describeCounts(1, 1)).toBe('1 list, 1 asset')
  })

  it('says none and several in the plural', () => {
    expect(describeCounts(0, 2)).toBe('0 lists, 2 assets')
  })
})
