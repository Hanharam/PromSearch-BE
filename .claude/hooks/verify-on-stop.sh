#!/bin/bash
# Stop 훅: Claude가 작업을 끝내려 할 때 코드가 바뀌었으면 테스트를 돌린다.
# 실패하면 exit 2로 결과를 Claude에게 돌려보내 스스로 고치게 한다.
# 같은 변경분은 한 번만 검증한다(해시 캐시는 .git 안에 둬서 커밋되지 않음).
set -u
input=$(cat)

# 이미 Stop 훅 때문에 이어서 작업 중이면 무한 루프 방지
if [ "$(echo "$input" | jq -r '.stop_hook_active // false')" = "true" ]; then
  exit 0
fi

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

paths=(src worker/src build.gradle worker/build.gradle settings.gradle)
changed=$( { git diff HEAD -- "${paths[@]}"; git ls-files --others --exclude-standard -- "${paths[@]}" | xargs cat 2>/dev/null; } )
[ -z "$changed" ] && exit 0

hash=$(printf '%s' "$changed" | shasum | cut -d' ' -f1)
cache="$(git rev-parse --git-dir)/claude-verified-hash"
[ -f "$cache" ] && [ "$(cat "$cache")" = "$hash" ] && exit 0

if out=$(./gradlew test :worker:test -q 2>&1); then
  echo "$hash" > "$cache"
  exit 0
fi

{
  echo "테스트가 실패했습니다. 고친 뒤 다시 끝내세요."
  # 실패한 테스트 이름과 메시지만 JUnit XML 리포트에서 뽑는다(로그 노이즈 제외)
  grep -l -E '<(failure|error) ' build/test-results/test/*.xml worker/build/test-results/test/*.xml 2>/dev/null |
    xargs grep -h -A1 -E '<testcase |<(failure|error) ' 2>/dev/null |
    grep -B1 -E '<(failure|error) ' | grep -oE '(classname|name|message)="[^"]*' | head -30
  # 컴파일 에러 등 테스트 리포트가 없을 때를 위한 출력
  echo "$out" | grep -E 'error:|FAILED|went wrong' -A2 | head -20
} >&2
exit 2
