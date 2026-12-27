# Windows 호스트 스크립트

WSL2 내부에서는 실행할 수 없는 Windows 전용 파일만 모아 둔 폴더입니다.

- `wslconfig.example`: `C:\Users\<사용자명>\.wslconfig`에 복사할 WSL2 Mirrored 설정 예시
- `attach-zigbee.ps1`: `usbipd-win`으로 Zigbee USB 동글을 고정 `VID:PID` 기준으로 WSL에 연결
- `start-smarthome.ps1`: 로그인/기상 시 WSL 깨우기 → USB 연결 → `scripts/boot-up.sh` 실행
- `install-autostart.ps1`: 관리자 권한 없이 Windows 시작프로그램(`SmartHome.lnk`)에 자동 등록
- `sleep-smarthome.ps1`: 유휴 상태(기본 15분) 확인 후 컨테이너 종료 + USB 분리 + `wsl --shutdown` + 최대 절전(S4) 진입
- `wake-smarthome.ps1`: 예약 기상(`07:00`) 및 수동 기상(Event ID 1) 시 스마트홈 자동 복구
- `install-power-schedule.ps1`: `00:00~07:00` 야간 자동 절전 & 자동 기상 작업 스케줄러 등록

## 1. 재부팅 자동 시작 등록 (일반 PowerShell)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "\\wsl.localhost\Ubuntu-24.04\home\<WSL사용자명>\smarthome\ops\windows\install-autostart.ps1" -HardwareId "10c4:ea60"
```

## 2. 야간 자동 최대 절전(00:00~07:00) 등록 (선택 · 일반 PowerShell)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "\\wsl.localhost\Ubuntu-24.04\home\<WSL사용자명>\smarthome\ops\windows\install-power-schedule.ps1" -HardwareId "10c4:ea60"
```

> 기본값 `10c4:ea60`은 Sonoff Zigbee 3.0 USB Dongle Plus (`ZBDongle-P`) 기준입니다. 다른 동글을 쓰신다면 `usbipd list`에서 `VID:PID`를 확인해 바꿔 넣어 주세요.
