# Lazuli

Ubuntu **24.04 LTS / 26.04 LTS**(클라우드 VM 및 물리 서버)를 위한 **SSH(CLI) + RDP(단일 앱 / XFCE4 데스크톱)** 프로비저닝 프로젝트입니다.

## 주요 기능

* **SSH 기본 CLI 접속**: SSH 접속 시 기존과 동일하게 Bash CLI 환경으로 연결됩니다.
* **단일 앱 RDP 모드 (`lazuli-app`)**:
  * CLI에서 `lazuli-app <명령어> [인자...]`로 앱을 예약한 뒤 RDP로 접속하면, 경량 WM(`openbox`) 위에서 해당 단일 앱만 실행됩니다.
  * 3분(기본 `180s`) 이내 미접속 시 자동 만료되며, 대기 중 `Ctrl+C` 또는 `lazuli-app --cancel`로 취소할 수 있습니다.
  * 포그라운드 실행 시 앱의 `stdout/stderr`를 CLI로 실시간 스트리밍하며, `&` 또는 `nohup`으로 백그라운드 실행도 지원합니다.
  * 단일 앱 창을 닫으면 해당 RDP 세션만 즉시 종료됩니다.
* **XFCE4 데스크톱 RDP 모드**: CLI에서 별도 예약 없이 바로 RDP로 접속하면 XFCE4 데스크톱 환경이 실행됩니다.
* **세션 자원 관리 및 프로세스 격리**:
  * `Policy=Default`, `KillDisconnected=true`, `DisconnectedTimeLimit=300` 설정으로 비정상 연결 끊김 시 5분간 재접속을 보장하고 이후 자동 종료합니다.
  * 각 RDP 세션은 독립된 `systemd` user scope(`cgroup`) + `dbus-run-session`에서 실행되어, RDP 세션이 종료되어도 SSH CLI에서 실행 중인 프로세스에 영향을 주지 않습니다.
* **보안 및 편의 기능**:
  * `xrdp`를 `127.0.0.1:3389`에만 바인딩하여 SSH 포트 포워딩 전용으로 동작합니다.
  * 화면 잠금/절전 비활성화, 한글 폰트(`fonts-noto-cjk`) 및 입력기(`fcitx5-hangul`), 클립보드 공유, PipeWire 오디오(`pipewire-module-xrdp`), Ubuntu 24.04/26.04 Polkit 팝업 억제가 자동 적용됩니다.
  * 최초 RDP 접속 시 생성되는 기본 폴더(`Desktop`, `Documents`, `Downloads` 등)를 숨김 디렉터리(`~/.xdg/`) 아래로 배치하여 홈 디렉터리를 깔끔하게 유지합니다.

## 설치 및 프로비저닝

Ubuntu 24.04 LTS 또는 26.04 LTS 서버에서 root 권한으로 실행합니다.

```bash
# 기본 minimal 프로파일 (핵심 SSH/RDP 기능만 설치)
sudo ./provision.sh

# styled 프로파일 (minimal + 디자인/CLI·GUI 꾸미기 레이어)
sudo ./provision.sh --profile styled

# 이미 minimal이 설치된 서버에 꾸미기 레이어만 추가/업데이트
sudo ./provision.sh --profile styled --profile-only
```

설치 후 상태 검증:

```bash
sudo ./verify.sh
```

설정을 원복하고 Lazuli 런타임을 제거하려면:

```bash
sudo ./uninstall.sh                  # 전체 제거 및 원복
sudo ./uninstall.sh --profile-only   # styled 꾸미기 레이어만 제거 (minimal 유지)
```

## 사용 방법

### 1. SSH 포트 포워딩 연결 (로컬 PC)

`xrdp`는 외부로 노출되지 않고 `127.0.0.1:3389`에만 바인딩됩니다. 로컬 PC에서 아래처럼 터널을 열어 접속합니다.

```bash
ssh -L 3389:127.0.0.1:3389 <사용자>@<서버주소>
```

### 2. 직접 RDP 접속 (XFCE4 데스크톱)

별도의 CLI 작업 없이 RDP 클라이언트(Windows 원격 데스크톱, Windows App, Remmina 등)에서 `127.0.0.1:3389`로 접속해 Linux 계정으로 로그인하면 XFCE4 데스크톱이 실행됩니다.

### 3. CLI에서 단일 앱 예약 후 RDP 접속

SSH 터미널에서 `lazuli-app`으로 원하는 앱을 예약합니다.

```bash
# 포그라운드 실행 (3분 대기 → RDP 접속 시 앱 로그 실시간 출력)
lazuli-app clion /path/to/project

# 백그라운드 / nohup 실행
nohup lazuli-app xfce4-terminal > app.log 2>&1 &

# 현재 예약 및 RDP 세션 상태 확인
lazuli-app --status

# 대기 중인 예약 취소
lazuli-app --cancel

# 기존 RDP 세션이 떠 있을 때 정리 후 새 단일 앱 예약
lazuli-app --force-close firefox
```

예약 후 3분 내에 RDP 클라이언트로 `127.0.0.1:3389`에 접속하면 해당 단일 앱만 화면에 표시됩니다.

## 참고 및 주의사항

* **Linux 계정 비밀번호 필요**: SSH 키 로그인만 설정된 클라우드 VM 계정은 `xrdp` 로그인을 위해 `sudo passwd <사용자>`로 비밀번호를 설정해야 합니다.
* **Snap 앱 주의**: Ubuntu 기본 Snap 패키지(Firefox, Chromium 등)는 `xrdp` 환경에서 cgroup/권한 충돌로 실행이 지연되거나 실패할 수 있습니다. 필요 시 공식 `.deb` 저장소나 PPA 버전 설치를 권장합니다.
* **동일 계정 동시 세션**: 네트워크 끊김 시 5분 재접속을 보장하기 위해 `Policy=Default`를 사용하므로, 동일 계정은 동시에 1개의 RDP 세션을 유지합니다. (다중 사용자는 각 계정별로 독립 세션을 동시에 사용할 수 있습니다.)

## 테스트

로컬(비루트 환경)에서 문법 검사 및 런타임 시뮬레이션 테스트를 실행할 수 있습니다.

```bash
./tests/test-runtime.sh
```
