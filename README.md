<div align="center">

# Lazuli Provision

**Ubuntu 24.04 LTS / 26.04 LTS** 서버를 위한  
**SSH(CLI) + RDP(단일 앱 · XFCE4 데스크톱)** 원클릭 프로비저닝 도구

[![License: MIT](https://img.shields.io/badge/License-MIT-cba6f7.svg?style=flat-square)](./LICENSE)
[![Ubuntu](https://img.shields.io/badge/Ubuntu-24.04%20LTS%20%7C%2026.04%20LTS-E95420.svg?style=flat-square&logo=ubuntu&logoColor=white)](#설치-및-프로비저닝)
[![Desktop](https://img.shields.io/badge/RDP-xrdp%20%C2%B7%20XFCE4%20%C2%B7%20Openbox-89b4fa.svg?style=flat-square)](#주요-기능)
[![Client](https://img.shields.io/badge/Companion%20App-Lazuli%20Client-cba6f7.svg?style=flat-square)](https://github.com/Sble0915/lazuli-client)
[![Profile](https://img.shields.io/badge/Profiles-minimal%20%7C%20styled-a6e3a1.svg?style=flat-square)](#프로파일-구성-minimal--styled)

[주요 기능](#주요-기능) · [프로파일 구성](#프로파일-구성-minimal--styled) · [설치 및 프로비저닝](#설치-및-프로비저닝) · [사용 방법](#사용-방법) · [Lazuli Client 연동](#lazuli-client-연동) · [라이선스](#라이선스)

</div>

---

## 소개

**Lazuli Provision**은 클라우드 VM 및 물리 Ubuntu 서버(24.04 LTS / 26.04 LTS)에 **보안성이 높은 SSH 터널 전용 RDP 환경**을 자동으로 구축해 주는 프로비저닝 스크립트 모음입니다.

평소에는 일반 SSH CLI 환경 그대로 사용하다가, GUI 앱이 필요할 때만 터미널에서 `lazuli-app <명령어>`를 실행해 **단일 앱 RDP 모드**로 띄우거나 전체 **XFCE4 데스크톱**으로 접속할 수 있습니다.  
전용 클라이언트인 **[Lazuli Client](https://github.com/Sble0915/lazuli-client)** 와 함께 사용하면 SSH 터널 생성과 단일 앱 RDP 전환까지 모두 자동으로 연동됩니다.

---

## 주요 기능

- **SSH 기본 CLI 유지**: SSH 접속 시 기존과 동일하게 Bash(또는 `styled` 프로파일의 Zsh) CLI 환경으로 연결됩니다.
- **단일 앱 RDP 모드 (`lazuli-app`)**:
  - CLI에서 `lazuli-app <명령어> [인자...]`로 앱을 예약한 뒤 RDP로 접속하면 경량 WM(`openbox`) 위에서 해당 앱만 실행됩니다.
  - 3분(기본 `180s`) 이내 미접속 시 자동 만료되며, 대기 중 `Ctrl+C` 또는 `lazuli-app --cancel`로 취소할 수 있습니다.
  - 포그라운드 실행 시 앱의 `stdout`/`stderr`를 CLI로 실시간 스트리밍하며, `&` 또는 `nohup` 백그라운드 실행도 지원합니다.
  - 단일 앱 창을 닫으면 해당 RDP 세션만 즉시 정리됩니다.
  - **OSC 777 자동 연동**: 실행 준비(`ready`) 및 종료(`closed`) 시그널을 출력해 [Lazuli Client](https://github.com/Sble0915/lazuli-client)에서 자동으로 RDP 탭으로 전환합니다.
- **XFCE4 데스크톱 RDP 모드**: 별도 예약 없이 바로 RDP로 접속하면 전체 XFCE4 데스크톱 환경이 실행됩니다.
- **세션 자원 관리 및 프로세스 격리**:
  - `Policy=Default`, `KillDisconnected=true`, `DisconnectedTimeLimit=300` 설정으로 네트워크 끊김 시 5분간 재접속을 보장하고 이후 자동 종료합니다.
  - 각 RDP 세션은 독립된 `systemd` user scope(`cgroup`) + `dbus-run-session`에서 실행되어, RDP 종료 시에도 SSH CLI 작업에 영향을 주지 않습니다.
- **보안 및 편의 기본값**:
  - `xrdp`를 **`127.0.0.1:3389`에만 바인딩**해 외부 포트 노출 없이 SSH 포트 포워딩 전용으로 동작합니다.
  - 화면 잠금/절전 비활성화, 한글 폰트(`fonts-noto-cjk`) · 한글 입력기(`fcitx5-hangul`), 클립보드 공유, PipeWire 오디오(`pipewire-module-xrdp`), Ubuntu 24.04/26.04 Polkit 팝업 억제가 자동 적용됩니다.
  - 최초 RDP 접속 시 생성되는 기본 폴더(`Desktop`, `Documents`, `Downloads` 등)를 숨김 경로(`~/.xdg/`) 아래로 배치해 홈 디렉터리를 깔끔하게 유지합니다.

---

## 프로파일 구성 (`minimal` / `styled`)

핵심 기능(`minimal`)과 디자인·개발 편의 레이어(`styled`)가 완전히 분리되어 있어 원하는 구성을 선택하거나 나중에 레이어만 추가·제거할 수 있습니다.

| 프로파일 | 포함 내용 | 추천 대상 |
| --- | --- | --- |
| **`minimal`** *(기본값)* | SSH + `xrdp`(127.0.0.1 전용) + `lazuli-app` 단일 앱 런타임 + XFCE4 + 한글 입력기/폰트 + PipeWire 오디오 + XDG 정리 | 가볍고 깔끔한 핵심 기능만 필요한 서버 |
| **`styled`** | `minimal` + **Catppuccin Mocha Frosted Glass UI**(`Orchis-Dark-Compact`, `Papirus-Dark`, 알약형 상단 패널, 좌측 `Plank` 독, `picom`) + **Zsh / Oh My Zsh / `btop` / `btm` / `fastfetch`** | 세련된 데스크톱 UI와 개발자 CLI 환경을 한 번에 구성하고 싶은 경우 |

자세한 `styled` 구성 요소는 [profiles/styled/README.md](./profiles/styled/README.md)를 참고하세요.

---

## 설치 및 프로비저닝

Ubuntu **24.04 LTS** 또는 **26.04 LTS** 서버에서 `root` 권한으로 실행합니다.

```bash
git clone https://github.com/Sble0915/lazuli-provision.git
cd lazuli-provision

# 1. 기본 minimal 프로파일 (핵심 SSH/RDP 기능만 설치)
sudo ./provision.sh

# 2. styled 프로파일 (minimal + Frosted Glass UI & 개발자 CLI)
sudo ./provision.sh --profile styled

# 3. 이미 minimal이 설치된 서버에 styled 레이어만 추가/업데이트
sudo ./provision.sh --profile styled --profile-only
```

### 상태 검증 및 제거

```bash
# 설치 상태 및 서비스 검증
sudo ./verify.sh

# styled 꾸미기 레이어만 제거 (minimal 유지)
sudo ./uninstall.sh --profile-only

# 전체 제거 및 기존 설정 원복
sudo ./uninstall.sh
```

> 기본 포트·타임아웃·설치 경로 등은 [config/defaults.env](./config/defaults.env)의 환경변수로 설치 전 커스터마이징할 수 있습니다.

---

## 사용 방법

### 1. SSH 포트 포워딩 연결 (일반 RDP 클라이언트 사용 시)

`xrdp`는 `127.0.0.1:3389`에만 바인딩됩니다. 로컬 PC에서 SSH 터널을 열어 접속합니다.

```bash
ssh -L 3389:127.0.0.1:3389 <사용자>@<서버주소>
```

### 2. 전체 데스크톱 접속 (XFCE4)

별도 예약 없이 RDP 클라이언트(Windows 원격 데스크톱, Windows App, Remmina 등)에서 `127.0.0.1:3389`로 접속해 Linux 계정으로 로그인하면 XFCE4 데스크톱이 실행됩니다.

### 3. CLI에서 단일 앱 예약 후 RDP 접속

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

예약 후 3분 내에 `127.0.0.1:3389`로 RDP 접속하면 해당 단일 앱만 실행됩니다.

---

## Lazuli Client 연동

전용 올인원 클라이언트인 **[Lazuli Client](https://github.com/Sble0915/lazuli-client)** (Windows · macOS · Android)와 함께 사용하면 더욱 편리합니다.

- SSH 접속 시 `127.0.0.1` RDP 터널을 자동으로 구성합니다.
- 터미널에서 `lazuli-app <명령어>`를 실행하면 OSC 777 시그널을 감지해 CLI 세션을 유지한 채 내장 RDP 탭으로 자동 전환합니다.
- 단일 앱 종료 시에도 `closed` 시그널을 감지해 자동으로 원래 화면으로 복귀합니다.

---

## 프로젝트 구조

```text
lazuli-provision/
├── provision.sh          # 메인 프로비저닝 스크립트 (--profile minimal|styled, --profile-only)
├── verify.sh             # 설치·서비스·설정 상태 검증 스크립트
├── uninstall.sh          # 설정 원복 및 런타임 제거 스크립트
├── config/               # defaults.env, Openbox, XFCE4, Polkit, XDG 기본 설정
├── lib/                  # OS 확인, 패키지 설치, xrdp/데스크톱/CLI 구성 모듈
├── runtime/              # lazuli-app, startwm.sh, lazuli-session-runner.sh
├── profiles/styled/      # 선택적 Frosted Glass UI & 개발자 CLI 레이어
└── tests/                # 비루트 로컬 문법 및 런타임 시뮬레이션 테스트
```

---

## 테스트

로컬(비루트 환경)에서 셸 문법 검사 및 런타임 시뮬레이션 테스트를 실행할 수 있습니다.

```bash
./tests/test-runtime.sh
```

---

## 참고 및 주의사항

- **Linux 계정 비밀번호 필요**: SSH 키 로그인만 설정된 클라우드 VM 계정은 `xrdp` 로그인을 위해 `sudo passwd <사용자>`로 비밀번호를 설정해야 합니다.
- **Snap 앱 주의**: Ubuntu 기본 Snap 패키지(Firefox, Chromium 등)는 `xrdp` 환경에서 cgroup/권한 충돌로 실행이 지연되거나 실패할 수 있습니다. 필요 시 공식 `.deb` 저장소나 PPA 버전 설치를 권장합니다.
- **동일 계정 동시 세션**: 네트워크 끊김 시 5분 재접속을 보장하기 위해 `Policy=Default`를 사용하므로, 동일 계정은 동시에 1개의 RDP 세션을 유지합니다(다중 사용자는 각 계정별로 독립 세션 동시 사용 가능).

---

## 라이선스

이 프로젝트는 **[MIT License](./LICENSE)** 하에 배포됩니다.  
Copyright © 2026 Sble0915.
