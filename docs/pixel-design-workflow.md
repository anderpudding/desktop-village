# 픽셀 디자인 스킬 사용

사용자 요청에 따라 `pixelcore`를 기존 `pixel-art-sprites`의 보조 스킬로 설치했다.

| 스킬 | 이 프로젝트에서의 역할 |
|---|---|
| `pixel-art-sprites` | 네이티브 픽셀 규격, 실루엣·색면·팔레트, PNG와 픽셀 포즈 제작·검토 |
| [pixelcore](https://github.com/xikhar/pixelcore/blob/d6ed15e496217985402e6ef0f6c37bb6d35d7b42/skills/pixelcore/SKILL.md) | 레이어·형태·재질·조명·움직임으로 장면을 분해하고, 새 시안과 효과를 구상·검토하는 보조 |

두 스킬은 남이 만든 작업 도구라서 저장소에 넣지 않고, 각자의 컴퓨터에서 `.agents/skills/`에 두고 쓴다. `pixelcore`는 아래 [설치와 검증](#설치와-검증)의 원본에서 받을 수 있고, `pixel-art-sprites`는 출처를 알 수 없다. 스킬이 없으면 [art-format.md](art-format.md)의 규칙을 따른다.

## 기준과 적용

사용자가 승인한 C 스타일의 숲속 연구 마을과 현재 앱 화면을 기준으로 한다. 넓은 하늘, 수평 한 줄 지면, 서로 다른 높이의 주택과 연구동, 최대 2동 겹침, 비대칭 숲과 작고 느린 환경 효과를 존중한다. 전체 규격은 [art-format.md](art-format.md)에 있다.

픽셀 디자인 작업에서 두 스킬을 함께 참조한다. 변경할 요소를 `레이어 / 실루엣 / 형태 / 재질 / 받거나 내는 빛 / 움직임`으로 정리하고, `pixelcore`의 관련 참고 문서만 읽는다. 재질은 [surfaces.md](https://github.com/xikhar/pixelcore/blob/d6ed15e496217985402e6ef0f6c37bb6d35d7b42/skills/pixelcore/references/surfaces.md), 빛은 [light.md](https://github.com/xikhar/pixelcore/blob/d6ed15e496217985402e6ef0f6c37bb6d35d7b42/skills/pixelcore/references/light.md), 움직임은 [motion.md](https://github.com/xikhar/pixelcore/blob/d6ed15e496217985402e6ef0f6c37bb6d35d7b42/skills/pixelcore/references/motion.md)를 사용한다.

현재 앱은 Swift·Core Animation과 PNG 공급자를 사용한다. 디자인 아이디어와 검토 결과는 이 구현에 맞춰 반영한다. `pixelcore` 엔진으로 별도 시안을 만들 때는 임시 작업 공간이나 디자인 문서 영역을 사용하고, 해당 스킬의 제작·검증 절차를 따른다. 시안 렌더와 실제 앱 렌더는 구분해 표시한다.

`pixelcore` 자체도 사용자의 기존 게임과 명시적 요청을 기본 규칙보다 우선한다([translate.md §2](https://github.com/xikhar/pixelcore/blob/d6ed15e496217985402e6ef0f6c37bb6d35d7b42/skills/pixelcore/references/translate.md)). 따라서 이 프로젝트에서는 승인된 PNG 규격·구도·차분한 분위기가 기준이며, 예제의 화면 구성이나 WebGL 조명 수치를 그대로 옮기지 않는다. 바람처럼 원인이 같은 움직임은 함께 검토하고, 별·창문·반딧불이의 서로 다른 타이밍은 사용자의 요청대로 유지한다.

## 이번 설치에서 적용한 검토

`pixelcore`의 장면 분해·고정 영역 캐시·발광과 가림·움직임 고정점 관점으로 현재 소스를 읽었다.

- `AmbientScene`은 하늘 바탕·별·구름·지형·나무·작은 효과·건물을 분리하고 고정 이미지를 캐시한다.
- `NightWindowLights`는 앞 건물의 가림을 반영한 유리 픽셀만 변화시킨다.
- `WoodlandFireflies`는 작은 빛과 비행 위치를 같은 배경 시간에서 계산하며 건물 뒤에서 합성한다.
- `VillageView`의 같은 배경 시간이 효과들의 동작 줄이기·정지·현재 프레임 저장을 담당한다.

설치 당시에는 스킬과 보조 활용 방식을 연결했다. 이후 첫 조명·건물 재질 적용은 [실제 앱 비교](design-concepts/2026-12-11/woodland-light-material/preview.html)와 [설계 분해](design-concepts/2026-12-11/woodland-light-material/DECISIONS.md)에 기록한다. `pixelcore`의 면광원·재질·접촉 음영 관점을 네이티브 조명과 PNG 제작에 맞춰 반영했다.

주민 외형·행동 개선은 [주민 검토](design-concepts/2026-12-11/woodland-residents/preview.html)와 [주민 설계](design-concepts/2026-12-11/woodland-residents/DECISIONS.md)에 기록한다. `characters.md`의 tiny figure 부품 구성, 실루엣 변주, 보행 거리와 발 접지, 작은 주변 인물의 행동을 7×11 네이티브 아트와 배달 시뮬레이션에 적용한다. 환경 효과와 같은 동작 줄이기 설정을 존중한다.

주민 사이의 짧은 인사와 대화는 [만남 검토](design-concepts/2026-12-11/woodland-encounters/preview.html)에 기록한다. 같은 작은 인물 지침을 따라 한 번의 손 인사와 지연된 1px 고개 반응으로 표현하고, 배달 우선·한 번에 한 쌍·개별 만남 간격으로 차분한 분위기를 유지한다.

집·연구동 방문은 [출입 검토](design-concepts/2026-12-11/woodland-visits/preview.html)에 기록한다. 실제 문 위치와 앞 건물의 가림을 사용하고, 몸 돌리기·안으로 물러서기·문틀에 가려지는 작은 포즈를 네이티브 캐시에 더했다. 원본 건물 PNG는 변경하지 않는다.

시간대별 생활 패턴은 [낮·밤 비교](design-concepts/2026-12-11/woodland-routines/preview.html)에 기록한다. 기존 동작과 아트는 유지하고 목적지·체류 시간·방문 간격으로 일상을 표현한다. pixelcore의 작은 주변 인물과 느린 행동 타이밍 관점을 참고하며, 바깥 주민 비율과 실제 네이티브 관찰값으로 마을의 생활감을 확인한다.

체류 중인 건물의 밤 창문은 [체류 조명 비교](design-concepts/2026-12-11/woodland-occupied-windows/preview.html)에 기록한다. pixelcore light §17의 발광 상태 전환과 재질·가림 관점을 네이티브 캐시에 적용했다. 입퇴실을 원인으로 하는 느린 밝기 변화와 작은 자기 건물 반사를 추가하고, 기존 창문별 주기와 동작 줄이기를 유지한다.

기와집 마을 개편은 [새 건물과 실제 앱 비교](design-concepts/2026-12-11/cozy-cottages/preview.html)에 기록한다. 사용자 첨부 이미지 세 장에서 작은 아치 입구·기와 지붕·공통 회벽 재질과 지붕선의 변주를 추출했다. pixelcore `translate.md`의 참조 분해 관점을 사용하되 원근·지형은 기존 측면 구도를 유지한다. pixel-art-sprites의 네이티브 정수 격자·32색 이내 팔레트·성장 실루엣 원칙으로 연구동 48종, 집 16종, 회관 8단계를 새로 그렸다. 분야별 색 대신 형태와 원본 그림 간판을 사용한다. 주민 출입·굴뚝·밤 창문은 새 PNG의 명시적 앵커와 동일한 네이티브 조명 코드에 연결한다.

그 후의 [분야별 연구동 구조 개편](design-concepts/2026-12-11/cozy-field-forms/preview.html)은 공통 박공집 틀을 없애고 분야마다 다른 큰 형태를 먼저 설계했다. 같은 따뜻한 팔레트를 유지하며 채광 작업실·서가 탑·원형 음악당·태엽 공방·장터·온실을 네이티브 격자로 그린다. 간판 없는 원색 그림과 단색 실루엣을 1–8단계 전체에서 검토하고 실제 앱 배치·출입·조명까지 확인한다. 마스크 유사도는 작은 장식만 달라지는 퇴행을 막는 보조 지표이며 분야 인식에 대한 사용자 평가를 대신하지 않는다.

[중심 회관 개편](design-concepts/2026-12-12/cozy-civic-heart/preview.html)은 연구동과 재료를 공유하면서 넓은 아치 현관·작은 시계 지붕·양쪽 공동실로 중심축을 만든다. pixel-art-sprites의 단계별 실루엣·팔레트·정수 격자와 pixelcore의 형태·재질·빛 관점을 적용한다. 8단계의 실제 폭·높이·면적 성장과 연구동보다 큰 규격, 낮·밤에서의 중심성과 기존 마을 구도를 확인한다. 이번 개편에서 연구동과 주택 PNG는 변경하지 않았다.

[창과 메뉴 개편](design-concepts/2026-12-28/village-ui/preview.html)은 도감을 펼친 책으로, 메뉴·안내·설정을 종이와 나무로 바꾼다. pixelcore로 재질과 빛을 정하고, 앱 그림은 pixel-art-sprites의 정수 격자와 제한된 팔레트로 따로 만들었다. 규격은 [art-format.md](art-format.md#창과-메뉴의-그림)에 있다.

## 설치와 검증

- 원본: [xikhar/pixelcore](https://github.com/xikhar/pixelcore), 스킬 `skills/pixelcore`, 버전 `0.2.0`.
- 고정 커밋: `d6ed15e496217985402e6ef0f6c37bb6d35d7b42`.
- 경로: `.agents/skills/pixelcore/`. 프로젝트용 설치이며 기존 스킬 옆에 둔다. git에는 올리지 않는다.
- 시스템 `skill-installer`로 설치했고, 공식 MIT 라이선스도 함께 보존했다.
- Node `v22.23.2`, JavaScript 모듈 182개의 문법 검사 통과. PNG 인코딩·디코딩과 Oklab 색 변환 왕복 검사 통과.
- 동봉된 기본 예제를 임시 폴더에서 브라우저·GPU 없이 로드하고 120틱 진행하는 `node-run` 검사 통과. 이 수치는 화면 렌더 성능 측정이 아니다.
- 브라우저·WebGL2·GPU 렌더·영상 인코딩 전체 `selftest`는 실행하지 않았다.

상세 버전·무결성과 실행 결과는 [pixelcore-installation.json](tooling/pixelcore-installation.json)에 있다. 새 스킬은 다음 턴부터 프로젝트 스킬로 사용할 수 있다.
