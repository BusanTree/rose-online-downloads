# RoseOnline 0.2.1 | Mac 소스 키트

이 키트는 Mac 실행 파일의 빌드 입력입니다. Windows 로컬 통합본은 별도 대응 소스를 사용합니다. 게임 에셋, 음악, 계정이나 실서버 설정, 설치용 글꼴, 번역기 실행 파일은 포함하지 않습니다.

## 원본과 적용 순서

macOS의 Xcode 명령줄 도구와 rustup이 필요합니다. 작업 디렉터리를 이 키트의 최상단으로 바꾼 뒤 아래 두 명령을 실행하세요. 빌드는 공개 코드만 내려받습니다. 게임 설치 폴더를 복사하거나 업로드하지 마세요.

    bash build.sh
    bash package.sh

- out/client: shid0x/rose-offline-client b6430a24252ee258cbaac19c7fba01864b9f5505. common.patch를 먼저, mac.patch를 그 다음 적용합니다. 두 패치 모두 필수입니다.
- out/rose-offline: shid0x/rose-offline f9804ae0d7f8fefc3018900430ee77faa0ce9dc6. rose-offline.patch 적용. 클라이언트가 연결하는 파일 리더, 언어 처리, 네트워크 및 전투 수치 계산 코드만 수정합니다. 서버 배포는 없습니다.
- out/egui: exjam/egui cc52964889bf41d3268a553836515f7e17fc6e48. egui.patch 적용. 나머지 의존성은 공통 Cargo.toml 및 Cargo.lock에서 고정합니다.
- 수동 적용은 해당 원본 최상단에서 git apply -p1 --check와 git apply -p1 순서입니다. 패치 경로는 절대 경로를 사용하세요. 이전 버전 패치 위에 누적 적용하지 마세요.
- macOS 12.0 배포 대상, Rust 1.85.1, aarch64-apple-darwin. Apple Silicon에서 우선 검증합니다. Mac 진입점은 src/mac_app.rs이며 Windows src/main.rs를 실행하지 않습니다. Tokio time, CoreAudio, Metal, BC 압축, 한글 시스템 서체 및 로컬 폴더 선택을 사용합니다.

## 0.2.1 호환 범위

- 전직은 다음 접속에서 기존 캐릭터 직업 필드를 읽습니다. 게임 클라이언트에서 관리자용 HTTP 요청이나 권한 처리를 하지 않습니다.
- 지원 서버는 고정 수치가 있는 본인에게만 캐릭터 정보 다음에 0x7fd 메시지를 보냅니다. 형식은 버전 1, 비트마스크, 8개 i32 LE 순서입니다. 이동속도는 100으로 나눠 달리기에 적용하며, 탈것 탑승 중에는 고정값을 사용하지 않습니다. 해제 후 재로그인하면 해당 수치는 자동 계산됩니다.
- 구서버는 이 메시지를 전송하지 않아 기존 계산을 유지합니다. 구클라이언트는 새 메시지를 무시하므로 새 서버의 고정값 표시·이동이 일치하지 않을 수 있습니다. 실제 서버 조합별 접속 성공을 의미하지 않습니다.
- 이 키트로는 새 작업 폴더에서 빌드하세요. macOS 외 호스트에서 실행한 타입 검사와 실제 Mac의 로그인·플레이 검증은 구분합니다.

## 실행과 확인

RoseOnline.app을 본인이 사용할 수 있는 기존 RoseOnline 폴더 안의 client-data 및 config 폴더와 나란히 두세요. 앱이 폴더 선택을 요구하면 그 RoseOnline 폴더를 선택하세요. 기존 config/client.toml과 client-data/data.idx, VFS, rose mips, LANG/KO를 유지하세요. 예시 설정은 루프백용이므로 기존 파일을 덮어쓰지 마세요. 자동 로그인은 비활성입니다. F11, 왼쪽 Control+L 또는 화면 버튼으로 언어를 전환합니다. 기본 회화 사전은 내장하며 Windows 선택형 로컬 번역기는 사용하지 않습니다.

package.sh는 ad-hoc 서명 및 재압축 검사를 합니다. Apple 공증은 아닙니다. 별도 테스트 예제는 배포하지 않습니다. --mac-smoke-test와 --mac-metal-probe는 경로/설정/한글 또는 그래픽 장치 확인이며 실제 접속, 한글 조합·전송과 조작 반응 검사는 실기에서 별도로 필요합니다.

원본 라이선스와 수정 내역은 LICENSE 및 NOTICE 파일을 따릅니다. 프로그램은 AGPL-3.0 조건으로 제공되며, 재배포 시 해당 버전의 전체 대응 소스와 빌드 절차도 동일한 조건으로 제공하세요. 이 압축은 원본 고정 위치와 패치 묶음이며 의존성 전체의 오프라인 사본이 아닙니다.
