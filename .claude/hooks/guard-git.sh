#!/bin/bash
# PreToolUse(Bash) 훅
# - develop/prod 직접 push, force push 차단 (--force-with-lease는 허용)
# - 현재 커밋에 대한 pre-pr 리뷰 없이 gh pr create 차단
input=$(cat)
cmd=$(echo "$input" | jq -r '.tool_input.command // ""')

# 명령이 실행될 폴더: 세션 cwd에서 시작해 명령 안의 `cd`를 따라간다
dir=$(echo "$input" | jq -r '.cwd // empty')
dir=${dir:-$PWD}

# 명령을 && || ; | 줄바꿈 단위로 나눠 각 조각만 검사한다
segments=$(printf '%s\n' "$cmd" | sed -E 's/(&&|\|\||;|\|)/\n/g')

while IFS= read -r seg; do
  seg=$(echo "$seg" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
  case "$seg" in
    cd\ *)
      target=$(echo "${seg#cd }" | sed -E "s/^['\"]//; s/['\"]$//")
      target=${target/#\~/$HOME}
      case "$target" in /*) dir=$target ;; *) dir="$dir/$target" ;; esac
      ;;
    git\ push*|git\ *\ push*)
      if echo "$seg" | grep -qE -- '--force([[:space:]]|$)|[[:space:]]-[a-zA-Z]*f[a-zA-Z]*([[:space:]]|$)'; then
        echo "force push는 막혀 있습니다. --force-with-lease를 쓰거나 사용자가 직접 실행하세요." >&2
        exit 2
      fi
      if echo "$seg" | grep -qE '([[:space:]:]|^)(develop|prod)([[:space:]]|$)'; then
        echo "develop/prod로 직접 push할 수 없습니다. type/#issue-summary 브랜치에서 PR로 올리세요." >&2
        exit 2
      fi
      ;;
    gh\ pr\ create*)
      gitdir=$(cd "$dir" 2>/dev/null && git rev-parse --absolute-git-dir 2>/dev/null)
      if [ "$(cat "$gitdir/claude-reviewed" 2>/dev/null)" != "$(git -C "$dir" rev-parse HEAD 2>/dev/null)" ]; then
        echo "현재 커밋에 대한 PR 전 리뷰가 없습니다($dir). pre-pr skill로 의도 점검을 먼저 하세요. 맥락 없는 리뷰는 PR이 올라가면 CI가 합니다." >&2
        exit 2
      fi
      ;;
  esac
done <<< "$segments"
exit 0
