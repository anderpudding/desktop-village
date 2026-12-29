# 마을의 책과 안내문

[preview.html](preview.html)을 브라우저에서 연다. 인터넷과 별도 서버가 필요 없다.

- 위쪽에서 화면·책 구성·언어·낮밤·상태·크기·배율을 바꾼다.
- 왼쪽은 변경 전 실제 앱 스냅샷, 오른쪽은 HTML 시안이다. 1×는 브라우저 확대 100%에서의 논리 크기다. 큰 화면에서는 나란히, 좁은 화면에서는 위아래로 놓인다. 잘리는 비교 창은 가로·세로 스크롤한다.
- 책의 유물을 클릭하거나 방향키로 고른다. Tab으로 항목 페이지에 간 다음 긴 본문을 스크롤할 수 있다. 선택만으로 새 표시가 없어지지 않는다.
- 아래쪽에서는 제목 글꼴 후보, pixelcore의 재료색·면 방향·빛, 연구 간판과 고정 모서리 타일, 입력 상태 PNG를 비교한다.

**추천: 01 마을 사전 + 시스템 제목 글꼴.** 30종을 한 펼침에서 살피기 쉽고, 본문을 읽는 공간이 분명하다. 02 연구 기록장은 얇은 목재 표지·실 제본·괘선과 가로 항목 구성으로 비교한다.

실제 외부 픽셀 글꼴을 적용한 비교는 승인 전 다운로드 금지 조건 때문에 보류했다. 후보 출처와 라이선스는 [DECISIONS.md](DECISIONS.md)에 있다.

## 파일

| 경로 | 무엇인지 |
|---|---|
| `baseline/` | 소스 기준 커밋의 실제 앱 화면 60장, 스냅샷 로그와 크기 목록 |
| `assets/` | 원본 크기의 PNG 조각·간판·복사한 기존 유물·회관. 최종 앱 자산 폴더가 아님 |
| `renders/` | 브라우저 시안과 WebGL2 재질 참고 PNG. 파일 이름으로 화면·상태·언어·테마를 구분 |
| `material-study/` | pixelcore용 낮밤 설계 입력과 생성된 계획, 렌더 로그 |
| `tools/` | 앱 파일을 건드리지 않는 재현·검증 도구 |
| `qa-*.json`, `QA.md` | 실제 확인 결과와 한계 |
| `shots/LOG.md` | pixelcore 검토 라운드와 예외 판단 |

## 재현

저장소 루트에서 실행한다. Python 3, Node 22 이상, Chrome과 설치된 `.agents/skills/pixelcore`가 필요하다. 추가 패키지는 설치하지 않는다.

```sh
python3 docs/design-concepts/2026-12-28/village-ui/tools/build_assets.py
python3 docs/design-concepts/2026-12-28/village-ui/tools/validate_assets.py
node docs/design-concepts/2026-12-28/village-ui/tools/material_study.mjs
node docs/design-concepts/2026-12-28/village-ui/tools/capture_review.mjs
node docs/design-concepts/2026-12-28/village-ui/tools/check_interaction.mjs
node docs/design-concepts/2026-12-28/village-ui/tools/check_catalog_layout.mjs
node docs/design-concepts/2026-12-28/village-ui/tools/check_pixel_scaling.mjs
```

`material_study.mjs`는 엔진을 임시 폴더에 복사하고 사용한 임시 서버를 종료한다. 엔진은 앱과 미리보기에 포함하지 않는다. 화면 캡처 스크립트는 별도 headless Chrome 프로필을 쓰고 종료한다.

현재 앱 스냅샷을 다시 만들려면 `CODEX_PROMPT.md`의 `DV_UI_SNAPSHOT` 명령을 쓰되 `DV_DATA_DIR`는 반드시 임시 폴더로 둔다. `baseline/manifest.json`은 이번 저장 시점의 소스 커밋을 기록하므로 새 스냅샷으로 덮어쓰면 함께 갱신해야 한다.

## 승인할 것

1. 도감: 01 마을 사전 / 02 연구 기록장.
2. 제목: 시스템 글꼴 유지 / Neo둥근모 후보의 다운로드와 실제 비교 허용.

이 폴더는 1단계 산출물이다. `Sources/`, `Resources/`, `Tests/`에 적용하는 2단계는 승인 후에만 진행한다.
