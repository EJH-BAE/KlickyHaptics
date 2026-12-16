<p align="center">
  <img width="128" height="128" alt="KlickyHaptics" src="AppIcon.png" />
</p>

<h1 align="center">KlickyHaptics</h1>

> 기본 타건음으로 치실 겁니까, 청축으로 치실 겁니까?


맥북 내장 트랙패드의 진동으로 타건음을 만드는 macOS 메뉴 막대 앱입니다. 스피커나 헤드폰을 쓰지 않습니다. 실제 키가 부딪히는 소리에 진동으로 만든 타격음이 더해집니다.

[제품 사이트](https://ejh-bae.github.io/KlickyHaptics/) · [릴리스 내역](https://github.com/EJH-BAE/KlickyHaptics/releases)

## 시작하기

1. [Apple Silicon용 최신 DMG](https://github.com/EJH-BAE/KlickyHaptics/releases/latest/download/KlickyHaptics-arm64.dmg)를 열고 KlickyHaptics.app을 Applications 폴더로 드래그합니다. 복사가 끝나면 디스크를 추출하고 응용 프로그램에서 앱을 엽니다.
2. 설정 창에서 적축, 갈축, 청축을 번갈아 선택하고 같은 문장을 입력해 보세요. 적축은 동시에 내려앉고 갈축은 가벼운 걸림 뒤에 바닥음이 납니다. 청축은 첫 클릭이 더 강하고 두 소리 사이가 깁니다.
3. 다른 앱에서 쓰려면 **백그라운드에서 사용**을 켜고 시스템 설정 → 개인정보 보호 및 보안 → 입력 모니터링에서 KlickyHaptics를 허용합니다. 창을 닫으면 Dock에서 사라지고 메뉴 막대에서 설정을 바꾸거나 앱을 종료할 수 있습니다.

24가지 축에서 첫 타격 선명도, 스페이스바 세기, 복귀음 세기를 각각 조절하고 일반 키와 스페이스바로 테스트할 수 있습니다. 변경한 설정은 자동 저장합니다. 세기 100%를 넘는 구간에서는 축별 출력 여유에 따라 증폭량이 달라집니다. 타건 강도 반영은 기본으로 꺼져 있으며 켜면 내장 가속도계로 본체에 전해진 충격을 추정합니다. 입력 문자열을 기록하거나 전송하지 않습니다.

## 지원 환경

Apple Silicon 맥북, Force Touch 트랙패드, macOS 14 이상을 대상으로 빌드합니다. 비공개 시스템 인터페이스를 사용해 기기와 OS 버전에 따라 동작이 달라질 수 있습니다. v1.2.0은 자체 서명된 미공증 빌드로 macOS가 실행을 제한할 수 있습니다.

## 빌드와 테스트

Xcode Command Line Tools와 Swift 컴파일러가 필요합니다. 로컬 빌드는 최초 한 번 `sh setup-signing.sh`를 실행해 로그인 키체인에 KlickyHaptics 전용 코드 서명 인증서와 키를 만듭니다.

```sh
swiftc Sources/Pattern.swift Sources/Preferences.swift Tests/main.swift -o /tmp/klicky-tests
/tmp/klicky-tests
swiftc Sources/Updates.swift Tests/UpdateTests.swift -o /tmp/klicky-updates
/tmp/klicky-updates
sh build.sh
```

빌드하면 현재 폴더에 앱과 설치용 `KlickyHaptics-arm64.dmg`, 앱 업데이트용 `KlickyHaptics-arm64.zip`이 생성됩니다. DMG를 읽기 전용으로 열어 앱 서명과 ZIP 원본의 일치 여부를 검사합니다. 릴리스에 두 파일을 이 이름 그대로 첨부하세요.

## 업데이트와 입력 모니터링

v1.1.0 이하에서는 앱을 종료하고 최신 DMG를 열어 기존 위치의 앱을 한 번 교체하세요. v1.2.0부터는 설정 창이나 메뉴 막대에서 **업데이트 확인**을 누르면 됩니다.

**자동 업데이트 확인 및 알림**은 기본으로 켜져 있습니다. 앱 실행 시와 실행 중 12시간마다 GitHub에서 최신 정식 릴리스를 확인합니다. 새 버전이 있을 때 macOS 알림을 허용하면 버전당 한 번 안내합니다. 알림을 끄더라도 앱에서 직접 확인할 수 있습니다. GitHub 요청에 키 입력이나 설정은 포함하지 않습니다.

**다운로드 및 설치**를 선택하면 앱이 GitHub에서 ZIP을 받아 크기와 SHA-256, 버전과 코드 서명을 확인합니다. 검증을 통과한 앱을 같은 위치에 설치하고 다시 엽니다. 앱 폴더에 쓰기 권한이 필요합니다.

업데이트용 태그는 `v1.2.0`처럼 세 자리 버전을 사용합니다. 빌드 스크립트는 기존 앱의 서명 요건에 맞지 않는 빌드로 덮어쓰지 않습니다. `/tmp/klicky-updates KlickyHaptics.app`을 실행하면 임시 복사본에서 실제 GitHub 다운로드, 서명 검사, 교체와 복구를 시험합니다.

임시 서명에서 전환할 때는 한 번 더 허용해야 할 수 있습니다. 이후에는 같은 키체인 인증서와 앱 식별자로 빌드하고 같은 위치의 앱을 교체하세요. 기존 인증서를 삭제하거나 다른 맥에서 새로 만들면 서명 주체가 달라집니다. 권한은 macOS가 관리하므로 철회 또는 초기화 후에는 다시 허용해야 합니다.

배포용 인증서가 있으면 `KLICKY_SIGNING_IDENTITY`에 해당 인증서의 SHA-1 지문을 지정해 빌드하세요. 두 버전의 동일성은 `sh Tests/signing.sh 이전.app 새버전.app`으로 확인할 수 있습니다.

트랙패드 구동과 가속도계 데이터 해석에는 [nospeaker](https://github.com/os6/nospeaker)와 [apple-silicon-accelerometer](https://github.com/olvvier/apple-silicon-accelerometer)를 참고했습니다.
