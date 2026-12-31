솔재 차 상인의 청자 주전자와 인사

이 프로젝트에 Tripo 또는 Mixamo 출처의 GLB·FBX가 없어 Blender 4.5.18 LTS에서 직접 만든 입력 두 개를 사용한다. Tripo 이미지 변환이나 Mixamo 서비스는 사용하지 않았다. 첨부된 도구 안내 화면과 외부 파일도 사용하지 않았다.

프로젝트 루트에서 sh art/build.sh 를 실행한다. 기존 Soljae.blend를 먼저 내보내고 별도의 빈 Blender에서 kettle.glb와 greeting.fbx를 읽어 greeting.json을 만든다. 게임에는 JSON만 포함한다. 두 HTML은 file://로 실행 가능하다.
원본 입력을 다시 만들려면 아래 명령을 먼저 실행한다. GLB와 FBX 편집본이 있으면 덮어쓰므로 원본을 따로 보존한다.
"$HOME/Applications/Blender.app/Contents/MacOS/Blender" -b --factory-startup -t 2 --python-exit-code 1 -P art/greeting/make.py

다른 합법적인 로컬 파일은 KETTLE_GLB와 BOW_FBX 환경 변수에 절대경로를 지정한다. 이 경로는 제한적인 변환용이다.
- GLB는 주전자 하나만 포함하고 면별 단색 Base Color와 1200개 이하 삼각형으로 정리한다. 미터 기준 Y-up 밀리미터 정점으로 합치고 바닥이 0, 중심이 원점, 높이가 320mm가 되게 맞춘다. 손잡이 폭과 주둥이 방향은 테이블 위에서 확인한다. 텍스처는 지원하지 않는다.
- FBX는 직립한 단일 아마추어와 한 개의 인사 클립으로 준비한다. Blender의 -Y가 앞, +Z가 위다. 첫 프레임과 끝 프레임은 중립이며 5초 이내로 한다. mixamorig:Spine, mixamorig:Head 및 이름공간 없는 동명 뼈의 월드 방향에서 앞쪽 굽힘 두 채널만 추출한다. 전신 리타기팅이나 임의 축의 FBX 호환을 보장하지 않는다.
- 솔재에서 대각선 오른쪽 뒤로 이동해 떠돌이 차 상인에게 1.88m 안으로 접근하면 인사한다. 곧바로 E를 눌러 얼굴을 확인한다. 2초 이상 떨어졌다가 접근하면 다시 인사한다. 주전자는 기존 탁자의 가장 큰 단지 자리에 놓였다.
- npm run lint && npm run typecheck && npm test && node --test art/greeting/greeting.test.js contour.test.js prologue.test.js
