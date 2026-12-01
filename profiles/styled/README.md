# Lazuli `styled` Profile — Frosted Glass UI & Developer CLI

코어(`minimal`) 기능과 완전히 분리된 **Catppuccin Mocha Frosted Glass UI 및 CLI 꾸미기 레이어**입니다.

## 포함된 구성 요소

### 1. Frosted Glass XFCE4 데스크톱
* **컬러 & 테마**: Catppuccin Mocha 다크 팔레트 (`#181825` ~ `#1e1e2e`, `#cdd6f4`) + `Orchis-Dark-Compact` GTK/XFWM4 테마 + `Papirus-Dark` 아이콘 + `JetBrains Mono` / `Noto Sans CJK` 폰트
* **경량 유리 블러 컴포지터 (`picom`)**: XFWM4 내장 컴포지터 및 애니메이션을 끄고, `xrdp` 원격 환경에 최적화된 `xrender` 백엔드 `box` 블러와 창 투명도 규칙 적용 (`OnlyShowIn=XFCE;`로 단일 앱 모드에서는 미실행)
* **상단 알약형 반투명 패널 (`xfce4-panel` + `gtk.css`)**:
  * 기본 하단 패널 제거, 상단 바 전체 배경 투명화
  * 앱 메뉴, 작업 표시줄, 실시간 상태 위젯(`CPU % | RAM`), 시스템 트레이, 시계를 각각 둥근 모서리(`14px`) 반투명 알약(Pill) 형태로 렌더링
  * 우측 `CPU % | RAM` 위젯(`lazuli-status-pill`) 클릭 시 반투명 터미널에서 `btop`(또는 `btm`) 실시간 모니터 팝업 실행
* **좌측 투명 독 (`Plank`)**: `dconf` 및 런처 프리셋을 통해 좌측 세로 중앙 정렬 + `Transparent` 테마 자동 구성
* **배경화면 (`glass-bg.png`)**: 블러 투과가 자연스럽게 드러나는 저용량 다크 그라데이션 배경화면 자동 적용 (동적 RDP 모니터 이름 자동 대응)

### 2. CLI & 터미널 환경
* **반투명 터미널 (`xfce4-terminal`)**: 불투명도 `81%`, Catppuccin Mocha 16색 팔레트, `JetBrains Mono 10`, 메뉴바/스크롤바 숨김
* **Zsh + Oh My Zsh**: `/usr/local/share/oh-my-zsh` 공유 설치 + `zsh-autosuggestions` 플러그인 + 인터랙티브 진입 시 `fastfetch` 요약 배너 출력
* **시스템 모니터 & 별칭**: `btop`, `btm`(`bottom`, Catppuccin Mocha 테마), `fastfetch`, `tmux` 및 `rdp-app`(`lazuli-app` 호환 심볼릭 링크) 제공

## 설치 및 제거 방법

```bash
# 전체 설치 (minimal 코어 + styled 레이어)
sudo ./provision.sh --profile styled

# 이미 minimal이 설치된 서버에 styled 레이어만 추가/업데이트
sudo ./provision.sh --profile styled --profile-only

# 상태 검증
sudo ./verify.sh

# styled 레이어만 제거하고 minimal 상태로 복귀
sudo ./uninstall.sh --profile-only
```
