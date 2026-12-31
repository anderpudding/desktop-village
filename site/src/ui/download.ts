/** iPads say they are Macs, but Macs have no touch screen. */
export function isMac(n: { platform: string; maxTouchPoints: number }): boolean {
  return n.platform.startsWith('Mac') && n.maxTouchPoints <= 1
}

export async function sendToMac(url: string, n: Navigator): Promise<'shared' | 'copied' | 'dismissed' | 'failed'> {
  if (n.share) {
    try {
      await n.share({ url })
      return 'shared'
    } catch (e) {
      if ((e as DOMException).name === 'AbortError') return 'dismissed'
    }
  }
  try {
    await n.clipboard.writeText(url)
    return 'copied'
  } catch {
    return 'failed'
  }
}

/** The page offers the app itself. Elsewhere than on a Mac, its link to a Mac is of more use. */
export function mountDownload(root: HTMLElement) {
  if (isMac(navigator)) return
  const send = root.querySelector<HTMLButtonElement>('[data-send]')!
  const said = root.querySelector<HTMLElement>('[role=status]')!
  root.querySelector('[data-download]')!.classList.remove('button')
  document.querySelector<HTMLAnchorElement>('header [data-download]')!.href = '#download'
  send.hidden = false
  send.addEventListener('click', async () => {
    const url = location.origin + location.pathname
    const result = await sendToMac(url, navigator)
    said.textContent = result === 'copied' ? said.dataset.copied! : result === 'failed' ? url : ''
  })
}
