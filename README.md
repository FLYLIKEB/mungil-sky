# 문길 · 백합의 하늘

개인 보관용입니다. GitHub에서 **Mungil-Tea.html**을 Download raw file로 내려받아 WebGL 2 지원 Chrome에서 여세요. 이 파일 하나로 오프라인에서 실행됩니다. Enter로 시작하고 WASD 또는 방향키로 이동합니다.

## 다시 빌드하기

저장소 전체를 내려받고 루트에서 Node.js 22와 npm으로 실행합니다.

```sh
npm ci
npm run build
```

빌드하면 같은 위치에 Mungil-Tea.html이 생성됩니다. shell.html은 빌드용 템플릿입니다. 음성은 voices.json에 포함되어 있어 다시 생성할 필요가 없습니다.

기본 검사는 `npm run lint`, `npm run typecheck`, `node --test *.test.js`로 실행합니다. 추가 브라우저 검사인 `npm run verify`에는 Chrome과 로컬 전용 preview_server.py가 필요합니다. 출처와 버전별 기록은 SOURCES.txt에 있습니다.
