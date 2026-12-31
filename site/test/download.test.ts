import { expect, test, vi } from 'vitest'
import { isMac, sendToMac } from '../src/ui/download'

test('an iPad says it is a Mac', () => {
  expect(isMac({ platform: 'MacIntel', maxTouchPoints: 0 })).toBe(true)
  expect(isMac({ platform: 'MacIntel', maxTouchPoints: 5 })).toBe(false)
  expect(isMac({ platform: 'iPhone', maxTouchPoints: 5 })).toBe(false)
  expect(isMac({ platform: 'Win32', maxTouchPoints: 0 })).toBe(false)
})

const url = 'https://example.com/ko/'
const fake = (share: (() => Promise<void>) | undefined, writeText: () => Promise<void>) => {
  const copy = vi.fn(writeText)
  return { n: { share, clipboard: { writeText: copy } } as unknown as Navigator, copy }
}
const ok = async () => {}
const fails = (name: string) => async () => {
  throw new DOMException('no', name)
}

test('the link is shared, or copied where nothing can be shared', async () => {
  const shared = fake(ok, ok)
  expect(await sendToMac(url, shared.n)).toBe('shared')
  expect(shared.copy).not.toHaveBeenCalled()
  const none = fake(undefined, ok)
  expect(await sendToMac(url, none.n)).toBe('copied')
  expect(none.copy).toHaveBeenCalledWith(url)
  expect(await sendToMac(url, fake(fails('NotAllowedError'), ok).n)).toBe('copied')
})

test('closing the share sheet copies nothing', async () => {
  const { n, copy } = fake(fails('AbortError'), ok)
  expect(await sendToMac(url, n)).toBe('dismissed')
  expect(copy).not.toHaveBeenCalled()
})

test('says so when nothing works', async () => {
  expect(await sendToMac(url, fake(undefined, fails('NotAllowedError')).n)).toBe('failed')
  expect(await sendToMac(url, {} as Navigator)).toBe('failed') // As on a page without https.
})
