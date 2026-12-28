# 바탕화면 마을 (DesktopVillage)

[English below](#desktop-village)

파일을 휴지통에 버리면 주민들이 주워 가서 연구해요. 연구가 쌓이면 바탕화면 아래쪽의 작은 픽셀 마을이 조금씩 자라요. 따로 할 일은 없어요. 평소처럼 Mac을 쓰면 돼요.

![해 질 녘의 바탕화면 마을](docs/images/village.png)

**[최신 버전 내려받기](https://github.com/anderpudding/desktop-village/releases/latest)** (무료, macOS 14 이상)

## 마을이 보는 것, 하지 않는 것

**보는 것**
- 휴지통에 새로 들어온 파일의 종류, 크기, 날짜
- 파일 이름도 잠깐 (이름에 따라 나오는 유물이 있어요)

**하지 않는 것**
- 파일을 열어 내용을 보지 않아요.
- 버린 파일의 이름은 저장하거나 보여 주지 않아요.
- 업데이트를 확인하고 받을 때 말고는 인터넷을 쓰지 않아요.

## 왜 '전체 디스크 접근 권한'이 필요한가요?

macOS에는 휴지통만 허용하는 방법이 없어요. 휴지통에 무엇이 들어왔는지 알려면 이 권한이 필요해요. 그래도 마을은 휴지통만 봐요. 권한을 켜지 않아도 마을을 구경할 수 있지만, 자라지는 않아요.

## 설치하기

macOS 14 이상이 필요해요.

1. [Releases](https://github.com/anderpudding/desktop-village/releases/latest)에서 `DesktopVillage-….dmg`를 받아요.
2. DMG를 열고 앱을 **응용 프로그램** 폴더로 옮겨요.
3. 앱을 열고 안내를 따라 해요.

**어디에서 확인했나요?** Apple Silicon Mac의 macOS 27에서만 써 봤어요. Intel Mac과 macOS 14~26에서도 돌아가게 만들었지만 아직 직접 확인하지 못했어요. 네트워크 드라이브에 있는 사진을 배경화면으로 쓸 때도 마찬가지예요. 문제가 있으면 [Issues](https://github.com/anderpudding/desktop-village/issues)에 알려 주세요.

## 지우기

1. 메뉴 막대의 집 아이콘 → **설정**을 열어요.
2. 배경화면을 마을로 맞췄다면 **원래 배경화면으로 되돌리기**를 먼저 눌러요.
3. **로그인할 때 자동으로 시작**을 꺼요.
4. 집 아이콘 → **종료**를 누르고 앱을 휴지통에 버려요.

마을은 `~/Library/Application Support/DesktopVillage`에 남아 있어요. 다시 설치하면 이어서 자라고, 이 폴더를 지우면 마을도 사라져요.

## 직접 빌드하기

Xcode가 필요해요. 이 폴더에서 실행해요.

```sh
swift test
DV_SIGN_IDENTITY="Apple Development" scripts/bundle.sh
open build/DesktopVillage.app
```

Apple Development 인증서가 없으면 `DV_SIGN_IDENTITY`를 빼도 돼요. 다만 빌드할 때마다 전체 디스크 접근 권한을 다시 켜야 해요.

더 자세한 것은 [그림 형식](docs/art-format.md)과 [출시하는 법](docs/release.md)에 있어요.

## 라이선스

코드는 [MIT 라이선스](LICENSE)로 자유롭게 쓸 수 있어요. 그림과 앱 아이콘은 허락 없이 다른 곳에 쓸 수 없어요. 자세한 것은 [그림 사용 안내](LICENSE-ART.md)에 있어요.

---

# Desktop Village

Throw a file in the Trash and the villagers pick it up and study it. Little by little, the pixel village at the bottom of your desktop grows. There's nothing to manage: just use your Mac as usual.

**[Download the latest version](https://github.com/anderpudding/desktop-village/releases/latest)** (free, macOS 14 or later)

## What it looks at, and what it never does

**It looks at**
- the kind, size and dates of files newly put in the Trash
- their names, for a moment (some relics depend on them)

**It never**
- opens your files to look inside
- saves or shows the names of files you throw away
- uses the internet, except to check for updates and get them

## Why does it need Full Disk Access?

macOS has no way to allow only the Trash, and the village has to know what lands in there. It still looks only at the Trash. Without access you can watch the village, but it won't grow.

## Installing

Needs macOS 14 or later.

1. Get `DesktopVillage-….dmg` from [Releases](https://github.com/anderpudding/desktop-village/releases/latest).
2. Open it and move the app to your **Applications** folder.
3. Open the app and follow the guide.

**Where has it been tested?** Only on an Apple silicon Mac with macOS 27. It's built to run on Intel Macs and on macOS 14 to 26 too, but that hasn't been tried yet. The same goes for a wallpaper kept on a network drive. If something goes wrong, please open an [issue](https://github.com/anderpudding/desktop-village/issues).

## Uninstalling

1. Click the house in the menu bar and open **Settings**.
2. If the village is your wallpaper, click **Restore My Original Wallpaper** first.
3. Turn off **Start when I log in**.
4. Click the house, choose **Quit**, and move the app to the Trash.

Your village stays in `~/Library/Application Support/DesktopVillage`. It carries on if you install the app again; delete that folder and the village is gone.

## Building from source

You need Xcode. In this folder:

```sh
swift test
DV_SIGN_IDENTITY="Apple Development" scripts/bundle.sh
open build/DesktopVillage.app
```

Without an Apple Development certificate, leave out `DV_SIGN_IDENTITY`. You'll then have to turn on Full Disk Access again after every build.

More (in Korean): [art format](docs/art-format.md), [how to release](docs/release.md).

## License

The code is free to use under the [MIT License](LICENSE). The art and the app icon may not be used elsewhere without permission: see the [art license](LICENSE-ART.md).
