# Lazuli `styled` Profile

기능적인 코어(`minimal`)와 완전히 분리된 **디자인·꾸미기 전용 레이어**입니다.

## 디렉터리 규칙

* `lib/` — 설치·설정 모듈 (`10-cli-tools.sh`, `20-xfce-theme.sh` 등 순번대로 자동 실행)
  * 각 모듈은 `run_styled_module`, `verify_styled_module`, `uninstall_styled_module` 함수를 정의합니다.
* `config/` — `zsh`, `btm`, `fastfetch`, XFCE 테마/터미널 설정 등 디자인 설정 파일

## 실행 방법

```bash
# 코어(minimal) + 꾸미기(styled) 함께 설치
sudo ./provision.sh --profile styled

# 이미 minimal이 설치된 서버에 꾸미기 레이어만 추가/업데이트
sudo ./provision.sh --profile styled --profile-only
```
