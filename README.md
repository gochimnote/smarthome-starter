# SmartHome Starter (미니PC 없이 만드는 초저비용 스마트홈)

추가 미니PC나 브랜드 전용 허브 없이 **기존 Windows 11 Wi-Fi 데스크탑 + Zigbee USB 동글 1개**로 전동커튼·조명, Home Assistant, Apple Home(Siri), Tailscale 원격 제어, 야간 자동 절전(S4), 주간 자동 백업까지 구축하는 스타터 레포지토리입니다.

## 아키텍처 한눈에 보기

| 컨테이너 | 포트 | 역할 |
| :--- | :---: | :--- |
| `mosquitto` | `1883` | 인증 기반 MQTT 브로커 (내부 전용 이벤트 버스) |
| `zigbee2mqtt` | `127.0.0.1:8080` | Zigbee USB 동글 ↔ MQTT 번역기 (PC 로컬 전용 UI) |
| `homeassistant` | `8123` / `21063` | 자동화 두뇌 & Apple Home(HomeKit) 브리지 |
| `tailscale` | VPN | 공유기 포트포워딩 없이 밖(LTE/5G)에서 접속하는 비공개 VPN |

## 빠른 시작 (6부작 순서대로 따라하기)

### 2부: WSL2 Mirrored & Docker Engine + 첫 연결
1. `ops/windows/wslconfig.example` 내용을 `C:\Users\<Windows사용자명>\.wslconfig`로 저장하고 `wsl --shutdown` 후 Ubuntu-24.04를 켭니다.
2. Ubuntu 내부에 Docker Engine을 설치합니다. (Docker Desktop 대신 Ubuntu 내부 Docker Engine 권장)
3. 레포 클론 및 기본 스택 실행:
   ```bash
   git clone https://github.com/gochimnote/smarthome-starter.git ~/smarthome
   cd ~/smarthome
   cp .env.example .env
   cp homeassistant/secrets.yaml.example homeassistant/secrets.yaml
   # .env와 secrets.yaml의 MQTT_PASSWORD를 본인의 비밀번호로 수정하세요

   make init-mqtt
   make up-core
   ```
4. 브라우저에서 `http://127.0.0.1:8123`으로 접속해 초기 계정을 만듭니다.
5. iPhone에서 Apple Home 연결이 안 되면 관리자 PowerShell에서 집 Wi-Fi를 `Private`으로 바꾸고, WSL Hyper-V 방화벽에서 `TCP 8123, 21063` 인바운드를 허용합니다.

### 3부: Zigbee USB 동글 & 전동커튼 실전 페어링
1. Windows 관리자 PowerShell에서 `usbipd-win` 설치 후 최초 1회 바인딩:
   ```powershell
   winget install --exact --id dorssel.usbipd-win
   usbipd list
   usbipd bind --hardware-id <본인_동글_VID:PID>
   ```
2. WSL에 연결한 뒤 고정 경로 확인:
   ```bash
   ls -la /dev/serial/by-id/
   ```
3. 확인한 경로를 `.env`의 `ZIGBEE_DEVICE=`에 입력하고, `cp zigbee2mqtt/data/configuration.yaml.example zigbee2mqtt/data/configuration.yaml` 후 실행:
   ```bash
   make up-zigbee
   ```
4. `http://127.0.0.1:8080`에서 전동커튼 모터(또는 조명·센서)를 페어링합니다.
   * **주의**: Home Assistant에서 발견되는 USB 동글(ZHA) 알림은 Zigbee2MQTT와 충돌하므로 반드시 **무시(Ignore)**하세요.
   * 전동커튼 열기/닫기 방향이 반대라면 Zigbee2MQTT 또는 HA의 `motor_direction`을 `reversed`로 변경하면 바로 해결됩니다.

### 4부: Apple Home(Siri) + 커튼 자동화 (+ 보너스 조명 디밍)
* Apple Home에 노출할 기기만 `homeassistant/packages/homekit.yaml`의 `include_entities:`에 추가합니다.
* Apple 홈 허브 없이 가족(배우자 등) 아이폰도 Apple Home에 연결하려면 `homekit.yaml`의 주석된 2번째 브리지(`port: 21064`)를 활성화하고 방화벽에 `21064`를 추가하세요.
* 커튼 자동화 예제: `homeassistant/packages/curtain.yaml.example` → `curtain.yaml`
* 보너스 조명 감마 페이드 예제: `homeassistant/packages/lighting.yaml.example` → `lighting.yaml`

### 5부: 집 밖 원격 접속 (Tailscale) & 가족 초대
1. Tailscale 가입 후 스마트폰에 Tailscale 앱과 Home Assistant 앱을 설치합니다.
2. Tailscale 웹 콘솔 → Settings → Keys → **Auth key** 생성 후 `.env`의 `TS_AUTHKEY=`에 입력합니다.
3. 실행 및 전용 IP 확인:
   ```bash
   make up-remote
   docker exec tailscale tailscale ip -4
   ```
4. 폰에서 Tailscale ON 후 `http://<확인된_100.x.y.z>:8123`으로 접속합니다.

### 6부: 재부팅 15초 자동 복구 + 야간 최대 절전(00:00~07:00) + 주간 백업
* **재부팅 자동 시작**: `ops/windows/install-autostart.ps1` 실행 (관리자 권한 불필요)
* **야간 최대 절전(S4) & 자동 기상(선택)**: `ops/windows/install-power-schedule.ps1` 실행 (`00:00~05:45` 15분 유휴 감지 후 `wsl --shutdown` → S4 절전, `07:00` 자동 기상 & 복구)
* **주간 백업 등록** (매주 일요일 `07:30`, WSL 밖 Windows 폴더로 원자적 백업):
  ```bash
  make install-backup-timer
  make backup
  ```

## 자주 쓰는 명령어

```bash
make status     # 컨테이너 실행 상태
make validate   # Compose, 셸 문법, 비밀파일 추적 방지, HA 설정 검사
make mqtt-test  # MQTT 인증 발행 테스트
make backup     # 수동 백업 실행
```
