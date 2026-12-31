솔재 길가 정자  |  Blender 4.5 LTS

Soljae.blend의 일곱 메시에서 기와, 용마루, 목재 결구, 찻잎 문양을 직접 편집할 수 있다.
원점은 처마 중심이며 Blender의 +Z가 위쪽, -Y가 길 방향이다. 1 단위는 1m다.
재질의 뷰포트 표시 색상을 사용한다. 텍스처나 별도 확장은 필요 없다.

프로젝트 루트에서 편집을 저장한 뒤 아래 명령을 실행한다.
  sh art/build.sh
다른 Blender 실행 파일은 BLENDER 환경 변수로 지정한다.
export.py가 평가된 면과 재질을 밀리미터 단위의 Y-up 정점과 삼각형으로 soljae.json에 기록한다.
scenery.js에서 솔재 정자에만 배치하며 node build.cjs가 JSON을 번들에 포함한다.
플레이할 때는 Mungil-Tea.html 또는 Mungil-Preview.html 하나만 필요하다.

처음 설계로 다시 만들 때만 아래 명령을 쓴다. 편집한 blend를 먼저 별도 보관한다.
  "$HOME/Applications/Blender.app/Contents/MacOS/Blender" -b --factory-startup -t 2 --python-exit-code 1 -P art/model.py
  sh art/build.sh

검증 명령
  npm run lint && npm run typecheck && node --test *.test.js
  node prologue-check.cjs && node save-guard-check.cjs
  node wind-check.cjs && node wind-check.cjs mobile
