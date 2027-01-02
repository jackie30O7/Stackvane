# Stackvane 도움말

Stackvane은 메뉴 막대에 상주하며, Mac에 있는 모든 앱과 패키지를 출처·버전·제공자와 함께 보여 주고, 업데이트를 확인해 설치해 줍니다.

## 메뉴 막대 표시등
- **초록색**: 모두 최신입니다. **빨간색**: 업데이트가 있습니다. **청록색**: 업데이트 중입니다. **속이 빈 원**: 확인 중이거나 아직 확인하지 않았습니다.
- 표시등을 클릭하면 패널이 열립니다.

## 메뉴 막대 패널
- 업데이트가 있는 항목을 모두 보여 줍니다. 바로 입력하면 검색됩니다.
- **↑ ↓**로 선택, **Return** 또는 **이중 클릭**으로 업데이트, **오른쪽 클릭**으로 다른 동작, **⌘F**로 검색 필드로 이동합니다.
- **Esc**는 선택을 해제하고, 한 번 더 누르면 패널을 닫습니다.
- 패널에서 시작한 업데이트는 메인 윈도우를 열지 않고 패널 안에서 진행 상황을 보여 줍니다.

## 메인 윈도우
- 사이드바에서 그룹이나 출처별로 걸러 볼 수 있습니다. 위쪽 카드(업데이트, 주요 업데이트 등)를 클릭하면 해당 항목이 표시됩니다.
- **⌘F**, **↑ ↓**, **Return**, **이중 클릭**, **오른쪽 클릭**은 패널과 같습니다. **Esc**는 선택을 해제하고, 한 번 더 누르면 검색을 지웁니다.
- **⌘** 또는 **⇧**를 누른 채 클릭하면 여러 항목을 선택할 수 있습니다. **Return** 키나 오른쪽 위 버튼을 누르면 선택한 항목만 업데이트합니다.
- **{{Can't update}}**에는 Stackvane이 업데이트할 수 없는 항목이 표시되며, 이유는 **{{Status}}** 열에 나옵니다.
- 열 제목(**{{Name}}**, **{{Source}}**, **{{Version}}**, **{{Status}}**)을 클릭하면 해당 열로 정렬하고, 다시 클릭하면 순서가 반대로 바뀝니다.
- **{{Sort and filter}}** 메뉴의 **{{Export List…}}**을(를) 선택하면 현재 보이는 목록을 Numbers나 Excel에서 열 수 있는 CSV 파일로 저장합니다.

## 업데이트
- 업데이트는 Stackvane 안에서 진행 막대와 함께 실행됩니다.
- 암호가 필요하면 Stackvane이 자체 윈도우로 묻습니다. **{{Save in Keychain}}**을 선택한 경우에만 저장됩니다.
- 일부 앱은 종료해야 업데이트할 수 있습니다. 그런 경우 먼저 물어봅니다.
- 항목을 오른쪽 클릭하고 **{{Skip Version %@}}**를 선택하면 그 버전은 더 이상 알리지 않습니다.
- **{{Never Show Updates}}**를 선택하면 그 항목의 모든 업데이트를 숨깁니다. {{Settings}} › **{{Skipped Versions}}**에서 되돌릴 수 있습니다.
- 업데이트를 오른쪽 클릭하고 **{{What's New}}**을(를) 선택하면 업데이트 전에 변경 사항을 볼 수 있습니다. 페이지를 알 수 있는 항목에만 표시됩니다.

## 설치 및 제거
- 메인 윈도우 상단의 **+**(또는 **⌘N**)로 **{{Install Software}}**를 열고 이름을 입력하거나 GitHub 주소를 붙여넣으면 Homebrew로 설치할 수 있습니다.
- Homebrew에 없으면 **{{Look for the author's own tap}}**를 사용하세요. 설치 전에 출처를 확인할 수 있으며 해당 항목만 신뢰합니다.
- **{{Also search the App Store}}**을(를) 켜면 App Store 결과도 표시됩니다. 검색어는 Apple로 전송됩니다. 무료 앱은 여기서 설치할 수 있고 유료 앱은 App Store에서 열립니다. 무료 도구 mas가 필요합니다.
- 사이드바의 **{{More from the author of Stackvane}}**에 제작자의 다른 앱이 나옵니다. Mac에 Homebrew가 없으면 공식 설치 프로그램 다운로드를 안내합니다.
- 터미널에서 사용하려면 {{Settings}} › {{General}}에서 **{{Use the “stackvane” command in Terminal}}**을(를) 켜고 `stackvane help`를 입력하세요.
- 행 끝의 휴지통 아이콘(또는 오른쪽 클릭 후 **{{Uninstall…}}**)으로 제거합니다. 앱은 남긴 파일과 함께 표시되며 선택한 항목이 휴지통으로 이동합니다. 다른 앱과 공유할 수 있는 항목은 미리 선택되지 않습니다. iCloud 데이터와 문서는 건드리지 않습니다. 다른 패키지가 사용 중인 Homebrew 항목은 제거할 수 없습니다.
- 각 파일에는 이 앱의 것으로 판단한 이유가 표시됩니다. 메시지, 책갈피, 가상 머신처럼 이 Mac에만 있을 수 있는 데이터는 목록에 나오지만 미리 선택되지 않습니다. 제거한 뒤에는 휴지통을 비우기 전까지 같은 창이나 **{{Update History}}**에서 **{{Put Back}}**를 클릭해 파일을 복원할 수 있습니다. Homebrew가 제거한 앱은 다시 설치해야 합니다.

## 업데이트 출처
- **패키지 관리자**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust(rustup), RubyGems, mise, MacPorts, VS Code 확장 프로그램. Setapp, pip, Nix, conda 항목은 목록에만 표시하고 각자의 도구에 맡깁니다.
- **웹에서 다운로드한 앱**: 앱 자체의 업데이트 피드(Sparkle 또는 Electron), 개발사 서버, OpenUpdater 커뮤니티 레시피(하루 한 번 동기화), Installomator 규칙, Homebrew Cask 데이터.
- **직접 만든 앱**({{Settings}} › {{Sources}} › {{Self-made apps folder}}에서 정한 폴더): 로컬 소스 폴더와 GitHub, Gitee, Codeberg, GitLab 등의 릴리스를 확인한 뒤 소스에서 다시 빌드합니다.
- 설치된 항목이 없는 출처는 꺼져 있다가 항목이 생기면 자동으로 켜집니다.

## 설정
- **{{Style}}**: Stackvane 윈도우의 9가지 모양입니다. 기본값인 **{{Native}}**는 Finder처럼 Mac의 라이트/다크 모드와 강조 색상을 따릅니다.
- **{{General}}**: 언어, 로그인 시 실행, 권한 마법사.
- **{{Update Checks}}**: 확인 주기, 시작 시 확인, 알림, 개발 도구 소규모 업데이트 자동 설치(기본값 끔), Homebrew 종속 패키지, 커뮤니티 레시피 동기화.
- **{{Sources}}**: 출처를 끄면 목록, 업데이트 개수, 메뉴 막대 표시등에서 빠집니다.
- **{{Update History}}**: 무엇을 언제 업데이트했는지 보여 줍니다.

## 권한
- 권한 마법사는 Stackvane을 처음 실행할 때 열립니다. 나중에는 **{{Settings}} › {{General}} › {{Permissions…}}**에서 열 수 있습니다.
- **{{App Management}}**는 업데이트할 때 앱을 교체하기 위해, **{{Automation}}**는 업데이트 전에 앱을 종료하기 위해, **{{Notifications}}**은 새 업데이트를 알려 주기 위해 필요합니다.
- **{{Full Disk Access}}**: {{Needed to remove everything an app leaves behind. Without it, macOS keeps other apps' data out of reach.}}
- 각 버튼은 시스템 설정의 해당 페이지를 엽니다. 권한이 켜지면 초록색 **{{Enabled}}**이 표시됩니다.

## 팁
- GitHub CLI(`gh`)에 로그인되어 있으면 GitHub 확인에 그 로그인을 사용하므로 시간당 확인 횟수가 크게 늘어납니다.
- 문제가 있나요? **{{Settings}} › {{Help & Support}} › {{Report a Problem…}}**를 사용하세요.
