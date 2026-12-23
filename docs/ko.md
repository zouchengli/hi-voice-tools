# Hi Voice Tools · 녹음 배지 관리

macOS 14 이상에서 호환 USB 녹음 배지를 설정하는 독립 도구입니다. Apple Silicon과 Intel용으로 빌드한 유니버설 앱을 설치하므로 별도의 컴파일이 필요 없습니다. Intel Mac에서는 아직 직접 테스트하지 않았습니다.

~~~sh
brew install --cask zouchengli/tap/hi-voice-tools
open -a "Hi Voice Tools"
~~~

응용 프로그램 폴더 또는 Spotlight에서 **Hi Voice Tools**를 검색하세요. 앱은 임시 서명을 사용하며 Apple 공증을 받지 않았습니다. 처음 실행할 때 경고가 나오면 배포 출처를 확인하고 [Apple 안내](https://support.apple.com/ko-kr/102445)를 참고하세요.

이전 Formula 버전(1.0.0 또는 1.0.1)을 사용 중이라면 쓰기가 완료된 후 앱을 종료하고 아래 명령을 실행하세요. 프리셋과 백업은 유지됩니다.

~~~sh
brew uninstall --formula hi-voice-tools
brew install --cask zouchengli/tap/hi-voice-tools
~~~

업데이트하려면 `brew upgrade --cask hi-voice-tools`를, 제거하려면 `brew uninstall --cask hi-voice-tools`를 실행하세요.

지구본 메뉴에서 한국어를 선택하세요. 홈에서 ‘데모 시작’을 누르고 가상 기기 두 대를 선택한 다음 ‘시험 녹음’ 프리셋을 불러오세요. 변경 내용을 검토한 뒤 쓰기를 확인하고 한 대를 선택해 복원해 볼 수 있습니다. 데모에는 가상 인증 정보만 사용하세요.

실제 기기의 녹음과 업로드를 멈추고 USB 데이터 케이블로 연결하세요. 호환되는 SET.txt, SN.txt와 RECORD 폴더가 있는 로컬 외장 디스크가 필요합니다. 먼저 한 대를 백업한 후 변경 사항을 확인하세요. 빈칸은 기존 값을 유지합니다. 복원 시 전체 설정을 덮어씁니다. Finder에서 추출한 다음 분리하고 다시 연결해 시험 녹음하세요.

앱은 녹음 내용을 읽지 않습니다. 기기는 SET.txt에 암호를 평문으로 저장하거나 네트워크 연결 시 기존 녹음을 전송할 수 있습니다. 권한과 대상 주소를 확인하고 설정 파일, 키 및 백업을 공유하지 마세요. [소스와 라이선스](../README.md)
