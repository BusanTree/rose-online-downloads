# Rose Online Mac 클라이언트 포트

Windows용 .exe와 .bat는 macOS에서 직접 실행되지 않습니다. 이 포트는 같은 Rust 클라이언트를 macOS용으로 컴파일합니다. 공식 게임이나 게임 데이터 배포본이 아닙니다.

## 실행

1. 본인에게 사용 권한이 있는 **기존 RoseOnline 폴더 전체**를 Mac으로 옮기세요. 폴더명에 한글이나 공백이 있어도 됩니다. 이 소스 키트만으로는 게임 데이터가 생기지 않습니다.
2. 해당 Mac에 맞는 별도 바이너리 ZIP을 Finder에서 풀고 **RoseOnline.app**을 아래처럼 두세요. 앱을 다른 곳에 두었거나 macOS가 앱을 임시 위치에서 실행하면, 창에서 기존 RoseOnline 폴더를 선택하세요.

       RoseOnline/
         RoseOnline.app
         config/client.toml
         client-data/data.idx
         client-data/*.VFS
         client-data/rose mips/
         client-data/LANG/KO/

3. 앱을 더블클릭합니다. 배포자가 제공한 SHA-256과 일치하고 출처를 신뢰할 때만 여세요. ad-hoc 서명은 Apple 공증이 아닙니다. macOS에서 실행이 차단된 경우 앱을 한 번 실행해 본 뒤 시스템 설정 > 개인정보 보호 및 보안에서 해당 앱의 열기 허용 여부를 확인하세요. 보안 기능 전체를 끌 필요는 없습니다.
4. 로그인은 직접 합니다. 서버 주소와 포트는 **기존 config/client.toml**에서 읽습니다. 예시의 127.0.0.1은 로컬 테스트용이므로 기존 파일을 덮어쓰지 마세요. 자동 로그인 설정은 무시합니다. 언어는 화면 버튼, F11 또는 왼쪽 Control+L로 바꿉니다. 일부 Mac에서 F11은 fn 키가 필요합니다. 변경은 해당 폴더의 설정에 저장됩니다.

## 동작 범위

- 배포 대상 macOS 12.0 이상, Apple Silicon 우선. Intel 빌드는 별도 대상이며 Intel Mac에서 직접 확인해야 합니다. Metal 그래픽 장치와 BC 텍스처 압축, 텍스처 배열 및 충분한 GPU 한도가 필요합니다. 가상 머신은 제한될 수 있습니다.
- macOS 기본 한글 서체를 실행 시 읽습니다. 게임 대화·아이템 이름은 기존 로컬 데이터에서, 버튼 이미지는 기존 LANG/KO에서 읽습니다. 자체 UI 문구에는 일부만 한글 번역이 있어 영어가 남을 수 있습니다. 시스템 글꼴이나 게임 리소스를 재배포하지 않습니다.
- CoreAudio 기본 출력 형식을 따릅니다. 출력 장치를 열지 못하면 무음으로 계속합니다. Windows 전용 오디오 드라이버 변경은 반영하지 않습니다.
- 앱이 닫히면 터미널에서 기존 RoseOnline 폴더로 이동한 후 아래처럼 확인합니다. 오류를 전달할 때 계정·경로 등은 지우세요.

      ./RoseOnline.app/Contents/MacOS/RoseOnline --mac-smoke-test
      ./RoseOnline.app/Contents/MacOS/RoseOnline --mac-metal-probe
      ROSE_HOME="$PWD" ./RoseOnline.app/Contents/MacOS/RoseOnline

첫 검사는 임시 빈 인덱스와 테스트 설정으로 폴더 탐색, TOML, 한글 글리프와 번역만 확인합니다. 두 번째 검사는 Metal 어댑터와 BC 지원을 조회합니다. 둘 다 실제 렌더링, 사운드, 로그인 및 서버 접속 성공을 증명하지 않습니다. 실기에서는 로그인 화면, 언어 전환·저장, 소리, 캐릭터 선택과 맵 이동을 따로 확인하세요.

## 빌드 및 배포

macOS에서 Xcode 명령줄 도구와 rustup을 준비한 후 이 디렉터리에서 실행합니다. 처음에는 공개 소스와 Cargo 의존성 다운로드에 인터넷이 필요합니다. 본인 게임 폴더는 빌드 환경에 복사하지 마세요.

    bash build.sh && bash package.sh

기본 aarch64-apple-darwin. Intel은 별도 깨끗한 디렉터리에서 다음과 같이 실행합니다.

    export TARGET=x86_64-apple-darwin
    bash build.sh && bash package.sh

GitHub Actions: 저장소 루트에 이 키트만 넣고 Mac client 워크플로를 실행합니다. 표준 macos-15 러너에서 Apple Silicon을 빌드하고, 수동 실행에서 intel을 선택하면 별도 Intel 작업도 생성됩니다. 배포나 서버 작업은 하지 않습니다. 비공개 저장소는 무료 사용량을 확인하세요.

재현 가능한 고정 커밋과 소스 패치는 build.sh, client.patch, rose-offline.patch, egui.patch를 참조하세요. 라이선스는 NOTICE.txt 및 LICENSE 파일을 따릅니다. 바이너리를 타인에게 제공할 때는 이 빌드 키트와 해당 버전의 전체 대응 소스를 같은 조건으로 제공하세요. 키트는 패치와 원본 소스 위치를 제공하며 전체 의존성 사본은 아닙니다.
