export type Lang = 'en' | 'ko'
export type SceneId = 'desk' | 'fall' | 'meet' | 'study' | 'grow' | 'promise' | 'home'
export type FileKind = 'art' | 'history' | 'music' | 'tech' | 'trade' | 'mystic'

export interface Copy {
  meta: { title: string; description: string }
  scenes: Record<SceneId, { title: string; body: string }>
  files: Record<FileKind, { name: string; study: string }>
  promise: { looks: string[]; never: string[]; access: string }
  ui: {
    download: string
    requirements: string
    sendToMac: string
    copied: string
    again: string
    tested: string
    skipToDownload: string
    language: string
    trash: string
    source: string
    looksTitle: string
    neverTitle: string
    menu: string
  }
  /** Of the scenes, for the menu. */
  menu: Record<SceneId, string>
}

/** Korean follows docs/writing-tone.md: 해요체, and 합니다체 for the promises only. */
export const copy: Record<Lang, Copy> = {
  en: {
    meta: {
      title: 'Tucktown: throw a file away, and a tiny town grows',
      description: 'A free pixel village that lives in your Mac’s wallpaper and grows when you put files in the Trash.',
    },
    scenes: {
      desk: { title: 'You don’t need this one anymore, do you?', body: 'Pick a file and put it in the Trash. Or just scroll.' },
      fall: { title: 'Where do files go when you throw them away?', body: 'On a Mac with Tucktown, they fall into a tiny village.' },
      meet: { title: 'Someone was waiting for it.', body: 'A villager comes out, picks up your file and carries it off.' },
      study: {
        title: 'Now and then, one turns out to be a relic.',
        body: 'A study takes from 10 minutes to 2 hours. It carries on while your Mac sleeps.',
      },
      grow: { title: 'A little more, every time you tidy up.', body: 'In the app, this takes months. What you throw away decides which buildings rise.' },
      promise: { title: 'It never looks inside your files.', body: 'The village lives in your wallpaper, so it should be a good neighbor.' },
      home: { title: 'Your village starts here, too.', body: 'It stays behind your windows, with nothing to manage and no notifications.' },
    },
    files: {
      art: { name: 'Picture', study: 'Pictures go to Art Research.' },
      history: { name: 'Document', study: 'Documents go to History Research.' },
      music: { name: 'Song', study: 'Songs go to Music Research.' },
      tech: { name: 'Code', study: 'Code goes to Tech Research.' },
      trade: { name: 'Archive', study: 'Archives go to Trade Research.' },
      mystic: { name: 'Something else', study: 'Files nobody can place go to Mystic Research.' },
    },
    promise: {
      looks: [
        'The kind, size and dates of files newly put in the Trash.',
        'Their names, for a moment, because some relics depend on them.',
      ],
      never: [
        'It never opens your files to look inside.',
        'It never saves or shows the names of files you throw away.',
        'It never uses the internet, except to check for updates and get them.',
      ],
      access:
        'macOS has no way to allow only the Trash, so the app asks for Full Disk Access. Without it you can watch the village, but it won’t grow.',
    },
    ui: {
      download: 'Download for Mac',
      requirements: 'Free · macOS 14 or later · Notarized by Apple',
      sendToMac: 'Send the link to your Mac',
      copied: 'Link copied',
      again: 'Throw away another file?',
      tested: 'Which Macs has it been tested on?',
      skipToDownload: 'Skip to the download',
      language: '한국어',
      trash: 'Trash',
      source: 'Source code on GitHub',
      looksTitle: 'What it looks at',
      neverTitle: 'What it never does',
      menu: 'Scenes',
    },
    menu: {
      desk: 'The desk', fall: 'The fall', meet: 'The villager', study: 'The study', grow: 'Growing', promise: 'Privacy', home: 'Download',
    },
  },
  ko: {
    meta: {
      title: 'Tucktown: 파일을 버리면, 작은 마을이 자라요',
      description: 'Mac 배경화면에 사는 무료 픽셀 마을이에요. 휴지통에 파일을 버리면 조금씩 자라요.',
    },
    scenes: {
      desk: { title: '이 파일, 이제 필요 없죠?', body: '하나를 골라 휴지통에 버려 보세요. 그냥 스크롤해도 좋아요.' },
      fall: { title: '버린 파일은 어디로 갈까요?', body: 'Tucktown이 있는 Mac에서는 작은 마을로 떨어져요.' },
      meet: { title: '누군가 기다리고 있었어요.', body: '주민이 나와 파일을 주워 들고 걸어가요.' },
      study: {
        title: '가끔은 유물이 나오기도 해요.',
        body: '연구는 10분에서 2시간쯤 걸려요. Mac이 잠들어도 계속돼요.',
      },
      grow: { title: '정리할 때마다, 조금씩.', body: '실제로는 몇 달에 걸쳐 천천히 자라요. 무엇을 버리느냐에 따라 자라는 건물이 달라져요.' },
      promise: { title: '파일 속은 열어보지 않습니다.', body: '배경화면에 사는 마을이니, 좋은 이웃이어야 합니다.' },
      home: { title: '당신의 마을도 여기서 시작해요.', body: '창 뒤에서 조용히 지내요. 따로 할 일도, 알림도 없어요.' },
    },
    files: {
      art: { name: '사진', study: '사진은 미술 연구로 가요.' },
      history: { name: '문서', study: '문서는 역사 연구로 가요.' },
      music: { name: '음악', study: '음악은 음악 연구로 가요.' },
      tech: { name: '코드', study: '코드는 기술 연구로 가요.' },
      trade: { name: '압축 파일', study: '압축 파일은 교역 연구로 가요.' },
      mystic: { name: '그 밖의 파일', study: '정체 모를 파일은 신비 연구로 가요.' },
    },
    promise: {
      looks: [
        '휴지통에 새로 들어온 파일의 종류, 크기, 날짜를 확인합니다.',
        '파일 이름도 잠깐 확인합니다. 이름에 따라 나오는 유물이 있기 때문입니다.',
      ],
      never: [
        '파일을 열어 내용을 보지 않습니다.',
        '버린 파일의 이름을 저장하거나 보여 주지 않습니다.',
        '업데이트를 확인하고 받을 때 말고는 인터넷을 쓰지 않습니다.',
      ],
      access:
        'macOS에는 휴지통만 허용하는 방법이 없어 전체 디스크 접근 권한이 필요합니다. 권한을 켜지 않아도 마을을 볼 수 있지만 자라지는 않습니다.',
    },
    ui: {
      download: 'Mac용 내려받기',
      requirements: '무료 · macOS 14 이상 · Apple 공증',
      sendToMac: 'Mac으로 링크 보내기',
      copied: '링크를 복사했어요',
      again: '다른 파일도 버려 볼까요?',
      tested: '어떤 Mac에서 확인했나요?',
      skipToDownload: '내려받기로 건너뛰기',
      language: 'English',
      trash: '휴지통',
      source: 'GitHub에서 코드 보기',
      looksTitle: '보는 것',
      neverTitle: '하지 않는 것',
      menu: '장면',
    },
    menu: {
      desk: '책상', fall: '낙하', meet: '마중', study: '연구', grow: '성장', promise: '개인정보', home: '내려받기',
    },
  },
}
