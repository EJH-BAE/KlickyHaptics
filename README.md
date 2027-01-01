# KlickyHaptics

맥북 내장 트랙패드의 진동으로 키를 누르고 뗄 때의 감각을 바꾸는 macOS 메뉴 막대 앱입니다. 스피커 없이 24가지 축을 무료로 사용할 수 있습니다.

**[v1.4.0 DMG 다운로드](https://github.com/EJH-BAE/KlickyHaptics/releases/download/v1.4.0/KlickyHaptics-arm64.dmg)** · [설치 안내와 타건 체험](https://ejh-bae.github.io/KlickyHaptics/) · [SHA-256 확인](https://github.com/EJH-BAE/KlickyHaptics/releases/download/v1.4.0/SHA256SUMS)

## 설치

Apple Silicon 맥북, 내장 Force Touch 트랙패드와 macOS 14 이상이 필요합니다. 자체 서명한 미공증 앱으로 macOS가 실행을 제한할 수 있습니다.

다운로드 폴더에서 터미널을 열고 `shasum -a 256 KlickyHaptics-arm64.dmg`를 실행하세요. 위 SHA-256 목록의 DMG 값과 다르면 설치를 중단하세요.

1. 기존 앱을 종료하고 DMG를 열어 KlickyHaptics를 응용 프로그램 폴더로 옮기세요.
2. 앱에서 진동을 시험하세요. 다른 앱에서도 쓰려면 입력 모니터링을 허용하세요. 입력한 글자는 저장하거나 전송하지 않습니다.
3. **사용 설정**에서 앱별 진동, 보안 입력 중 진동, 절전 모드를 선택하고 타건 설정을 파일로 옮길 수 있습니다.

**업데이트**  GitHub Latest는 이전 서명과의 호환성을 위해 v1.2.0으로 유지합니다. v1.3.0과 v1.4.0의 앱 내 업데이트 확인은 Latest만 조회해 새 버전을 놓칠 수 있습니다. v1.3.0 이하라면 기존 앱을 종료하고 위의 v1.4.0 DMG로 직접 교체하세요. 이미 v1.4.0이라면 다시 설치할 필요가 없습니다.

**Pro**  8가지 진동 방식을 7일간 체험할 수 있습니다. 체험은 직접 시작하며 자동 결제되지 않습니다. 기존 공용 라이선스는 기기별로 재발급이 필요합니다.

## 공개 범위

KlickyHaptics는 클로즈드 소스 앱입니다. 이 저장소는 제품 사이트와 [설치 파일 및 변경 내역](https://github.com/EJH-BAE/KlickyHaptics/releases)을 제공합니다. GitHub의 자동 생성 소스 압축 파일에는 사이트와 문서만 들어 있습니다.

© EJH-BAE. [제3자 소프트웨어 고지](ThirdPartyNotices.txt)
