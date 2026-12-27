# 유물 30종 — 1단계 검토 기록

첨부 지침대로 `main`의 `f87365f`에서 `feat/relic-art` 브랜치를 만들고, 새 PNG와 제작·검증 자료만 추가했다. 앱 연결은 사용자 승인 후의 2단계다. 실제 앱을 실행하거나 종료하지 않았고 커밋·push·PR·병합도 하지 않았다.

## 추가한 파일

- `Resources/Art/meadow/cottage/relics/relic_<id>.png` 30개.
- [make_relics.py](../../../../scripts/art/make_relics.py): 물건별 고유 픽셀 행, 무작위 값·시간 메타데이터 없는 PNG 인코더, 등급별 시트 생성 명령.
- [validate_relics.py](../../../../scripts/art/validate_relics.py): 생성 스크립트를 가져오지 않는 독립 PNG 디코더와 검증.
- [render_relic_sheets.swift](../../../../scripts/art/render_relic_sheets.swift): macOS CoreText로 한국어 이름을 쓰고 원본을 정수 8배로 합성하는 검토 전용 도구. 앱이나 SwiftPM 테스트를 실행하는 도구가 아니다.
- 이 폴더의 밝은 배경·어두운 배경·실루엣 시트, 카탈로그·설계·검증 기록·검토 HTML.

기존 건물·집·회관·주민·하늘과 유물 카탈로그·앱 코드·보호 문서의 SHA-256이 변경 전과 일치한다. 기존 추적 파일의 변경이 없는지도 Git으로 확인했다. 특히 `README.md`, `docs/release.md`, `docs/art-format.md`, `Relics.swift`, `AtlasArt.swift`, `PixelCanvas.swift`, `RelicBookView.swift`를 바꾸지 않았다. 실제 저장 데이터·휴지통·배경화면에 접근하는 앱 실행을 하지 않았다.

## 자동 검증

`python3 -B scripts/art/validate_relics.py` 통과.

- Relics.swift의 실제 ID와 정확히 같은 30종. 일반 14·희귀 9·EPIC 5·전설 2.
- 일반 11×12, 희귀 12×16, EPIC 13×20, 전설 13×24 이하.
- PNG CRC와 행 필터를 직접 해석한 sRGB·8비트 RGBA, 투명도 0 또는 255.
- 상하좌우 완전 투명 여백 없음, 가장 아래 줄에 물건 픽셀 있음.
- 그림 30개와 13×24 바닥 중앙 기준으로 비교한 단색 마스크 30개가 모두 다름.
- 물건당 3–12색. 작은 단일 재질은 3단계, 복합 재질의 용은 12색을 쓴다.
- 실제 Pal.lights 10색을 소스에서 확인했다. 한밤의 등불만 #ffd76a 3픽셀을 사용하며, 다른 물건에는 발광색이 없다.

누락 ID, 반투명 픽셀, 크기 초과, 중복 실루엣, 금화에 잘못 들어간 발광색, CRC 손상 등 6가지 임시 불량 샘플을 만들어 검증기가 각각 거부하는 것도 확인했다. 불량 샘플은 임시 폴더 안에서만 만들었다. [독립 검사 결과](validation.json), [거부 검사](validator-negative-checks.json).

## 재현성과 시트

`python3 -B scripts/art/make_relics.py`를 같은 환경에서 다시 실행해 PNG 30개, 이름이 붙은 시트 3장, 카탈로그 파일의 SHA-256이 모두 동일함을 확인했다. [재현성 결과](reproducibility.json).

시트 3장은 각각 1176×1862px이며, 유물 원본 한 픽셀을 정확히 8×8px로 보여 준다. 한국어 이름과 ID는 Relics.swift에서 읽고 등급별로 묶었다. 이미지·실루엣은 nearest-neighbor로만 확대하며, 시트의 글자에 쓰인 CoreText 렌더링은 투명 원본 유물 PNG와 별개다. PNG 생성 자체는 Python 표준 라이브러리만 사용하고, 이름이 붙은 시트는 macOS의 xcrun/Swift와 시스템 글꼴을 사용한다. `--no-sheets`로 원본만 만들 수도 있다.

## 직접 열어 본 검토

최종 밝은 배경·어두운 배경·단색 시트를 직접 확인했다. 첫 시트에서 긴 천처럼 보인 양말의 발끝을 넓히고, 종의 몸통을 짧고 벌어진 형태로 바꾸었다. 빗자루는 금빛 빗살을 나눴고, 용은 날개 막과 하품하는 입을 분리해 식물처럼 읽히던 부분을 고쳤다.

상자류는 열린 플랩 / 밧줄 보따리 / 담요와 목재 궤짝 / 둥근 뚜껑과 자물쇠로 다르다. 종이류는 걸대의 세로 두루마리 / 높고 비뚤어진 종이 탑 / 펼쳐진 두 페이지 / 낮은 삼각 접힘으로 다르다. 시트의 자동 중복 검사는 외곽이 서로 다름을 확인하는 보조 수단이며, 이름을 가린 상태에서 모든 물건을 사람이 정확히 맞힌다는 의미는 아니다.

## 승인 후 남은 2단계

앱의 PNG 우선순위·fallback, AtlasArt 테스트, 유물 규격 문서 갱신, 일반·DV_RELEASE Swift 테스트, 임시 데이터와 가짜 휴지통만 사용하는 낮·밤 마을 및 `relics-all` 도감 확인은 **아직 수행하지 않았다**. 어두운 배경 시트는 원본 색 대비 검토이며 실제 밤 조명 합성이 아니다. HTML은 정적 링크와 이미지 비율을 검사했지만 브라우저 렌더나 WebGL/GPU 검증으로 주장하지 않는다.
