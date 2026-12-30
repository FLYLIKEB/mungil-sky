# 문길 · 백합의 하늘

[**Mungil-Tea.html 다운로드**](https://github.com/FLYLIKEB/mungil-sky/raw/refs/heads/main/Mungil-Tea.html)

저장소에 접근할 수 있는 GitHub 계정으로 로그인한 뒤 파일을 내려받으세요. WebGL 2를 지원하는 Chrome에서 파일을 열면 오프라인으로 플레이할 수 있습니다. WASD나 방향키로 이동하고, 터치 화면에서는 왼쪽 조이스틱을 사용하세요.

## 이어가기

기존 여정을 계속하려면 같은 기기와 브라우저 프로필에서 같은 경로의 파일을 열고 **이어가기**를 누르세요. 저장 기록은 브라우저에 남습니다. 다른 기기나 새 파일 경로로 자동 이전되지 않습니다.

## 모바일 게임 화면

여름 숲길

![햇살이 비치는 숲길을 걷는 문길](screenshots/after-touch-summer.png)

여우와 함께한 공터

![공터 너머로 보이는 상승 기류와 섬](screenshots/after-touch-clearing.png)

## 다시 빌드하기

저장소 전체를 내려받고 루트에서 Node.js 22와 npm으로 실행합니다.

```sh
npm ci
npm run build
```

빌드하면 같은 위치에 Mungil-Tea.html이 생성됩니다. shell.html은 빌드용 템플릿입니다. 음성은 voices.json에 포함되어 있어 다시 생성할 필요가 없습니다.

기본 검사는 `npm run lint`, `npm run typecheck`, `node --test *.test.js`로 실행합니다. 추가 브라우저 검사인 `npm run verify`에는 Chrome과 로컬 전용 preview_server.py가 필요합니다. 출처와 버전별 기록은 SOURCES.txt에 있습니다.
