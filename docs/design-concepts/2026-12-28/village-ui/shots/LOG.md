
## round 01 · min 10/45 · vs the spec · hud · shots/rounds/r01/sheet.png
- r01.1 [framing] 액자처럼 보이는 종이 -> 얇은 위쪽 면과 아래 단면으로 변경
- r01.2 [states] 하단 유물 잘림 -> 등급별 높이, 30종 표시 확인
- r01.3 [plain] 시스템 글꼴의 안티앨리어싱과 읽는 면 -> 스킬의 단색 면 및 고립 픽셀 지표 예외로 기록

COMPLETE (min 16/45): a complete working version exists. From here every round spends the time on the biggest difference or the next lever (process.md §9.1).

## round 02 · min 17/45 · vs the spec · hud · shots/rounds/r02/sheet.png
- r02.1 [states] 새 유물 점의 의미 불명확 -> 각 항목에 relicNew 원문을 항상 표시
- r02.2 [framing] 비율 열의 소수 좌표 -> 정수 너비 열과 아트 좌표 검증
- r02.3 [plain] 본문 뒤 면은 무늬를 넣지 않음 -> 읽기 요구를 우선하고 장면용 지표 예외를 결정 문서에 명시
SPENT plain (min 18/45) n/a: CODEX_PROMPT.md가 글 뒤의 약한 무늬와 시스템 글꼴을 요구한다. 읽는 종이를 단색으로 유지하며 조명은 별도 WebGL 참고 렌더로 검토한다.
  evidence: n/a: does not apply to this brief (not checked); NOTE the rounds measure it and its gap is open: one flat region of 42.4 % of the frame — box 398,52 456x570 #ece5d6, the middle-right: open in r02 and not moved since r01 (one flat region of 42.1 % of the frame)

## round 03 · min 26/45 · vs the spec · hud · shots/rounds/r03/sheet.png
- r03.1 [focal] 가장 큰 전설 유물이 표시와 겹칠 수 있음 -> 200pt 그림 면과 기록장 6배로 조정
- r03.2 [states] 누르는 상태의 작은 글자 명암비 부족 -> 12% 혼합으로 4.64:1 확보
- r03.3 [states] 두 책·언어·테마·크기에서 30종 확인 -> 480개 배치에 이름/그림 겹침 없음
SPENT states (min 26/45): 기본, 마우스 올림, 누름, 키보드 초점, 시작 지연 비활성 PNG와 실제 입력 결과를 qa-interaction.json에 기록했다. 미발견 칸은 선택 가능하므로 비활성으로 만들지 않는다.
  evidence: no number measures this lever: the reason stands

## round 04 · min 31/45 · vs the spec · hud · shots/rounds/r04/sheet.png
- r04.1 [framing] 비교 페이지의 소수 원점 -> 창과 재료 예시의 위치를 정수 좌표로 보정하고 1920/1280/1000px에서 검증
- r04.2 [states] 기준 화면과 기본값 차이 -> 첫 안내 자동 시작 해제, 재개 안내의 선택지 숨김, 일시정지 설정 복원 비활성
- r04.3 [plain] 요청된 2배 확대 보기에서 아트 확인 -> 1배 시스템 글꼴 가장자리 지표 예외는 QA에 계속 명시

## round 05 · min 37/45 · vs the spec · hud · shots/rounds/r05/sheet.png
- r05.1 [states] 새 표시가 작은 유물 끝을 가림 -> 두 구성의 별도 글자 공간을 확보하고 보이는 원본 픽셀 대조 8조합 통과
- r05.2 [focal] 30종과 긴 글의 최종 배치 -> 96상태 캡처, 480개 선택 배치, 입력 18검사 통과
- r05.3 [plain] 최종 2배 확대 시트 확인 -> 시스템 글꼴 1배의 고립 픽셀 경고와 실제 모니터/VoiceOver 미검증은 QA에 남김

HANDOVER (min 37/45, 82 %)
