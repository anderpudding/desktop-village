# Tucktown 웹사이트

파일 하나의 여행을 스크롤로 따라가는 소개 페이지다. 설계는 [설계 문서](../docs/superpowers/specs/2026-12-30-promo-website-design.md)에 있다.

Node 22가 필요하다. 아래 명령은 모두 `site/`에서 실행한다.

```sh
npm ci
npm run dev
```

## 검사

```sh
npm test            # 이야기, 문구, 주소 계산
npm run check       # 빌드하고 용량을 잰다
npx playwright install chromium firefox webkit   # 처음 한 번
npm run e2e         # 만들어 둔 dist/를 브라우저 네 가지로 확인한다. 먼저 빌드한다.
```

Firefox가 "Could not find profile folder"라며 켜지지 않으면 빈 폴더를 하나 만들고 `CFFIXED_USER_HOME=<그 폴더>`를 앞에 붙인다.

## 고칠 때

| 바꾸는 것 | 어디에서 |
|---|---|
| 문구 | `src/copy.ts`. 제목에 새 글자를 쓰면 `scripts/subset-font.py`로 글꼴을 다시 만든다. |
| 장면의 길이 | `src/story/timeline.ts` |
| 장면의 연출 | `src/story/scenes/` |
| 건물, 주민, 하늘 | 앱에서 고친 뒤 `scripts/export-art.sh`. `public/art/`를 직접 고치지 않는다. |
| 정지 그림, 공유 그림 | `npm run build && npm run stills`. 장면의 모습이 바뀌면 다시 찍는다. |

## 공개

`main`에 들어가면 [site.yml](../.github/workflows/site.yml)이 검사하고 올린다. 저장소 변수 두 개를 쓴다.

- `SITE_URL`: 공개 주소. `/`로 끝난다. 하위 경로도 된다.
- `SITE_PUBLIC`: `true`일 때만 올린다.

`SITE_URL=https://example.com/desktop-village/ npm run build` 뒤 `BASE=/desktop-village/`와 같은 `SITE_URL`로 `npm run e2e`를 실행하면 하위 경로에서도 확인할 수 있다.
