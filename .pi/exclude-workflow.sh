#!/usr/bin/env bash
# Keep this template's AI workflow out of the implementing repository: add its paths to the
# clone-local .git/info/exclude, which git never commits. copier runs this after a copy
# (copier.yml `_tasks`) and after an update (copier.yml `_migrations`), so a repository does
# not get one developer's workflow in its history, and `copier update` does not see the
# untracked files as a dirty tree.
#
# .git/info/exclude is per clone: the files stay on disk, untracked, and colleagues never
# receive them. Running this again refreshes the block in place; entries outside it are kept.
set -euo pipefail

# The script lives in <project>/.pi/, which is also the tree copier generated into (possibly a
# subdirectory of the git repository).
cd "$(dirname "${BASH_SOURCE[0]}")/.."

# Also the temporary, non-git renders copier makes during an update: nothing to do there.
root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
# Paths are relative to the git root, so a template generated in a subdirectory stays right.
prefix=$(git rev-parse --show-prefix)
exclude=$(git rev-parse --git-path info/exclude)
mkdir -p "$(dirname "$exclude")"

begin='# default-template: AI workflow, local to this clone (untracked on purpose)'
end='# default-template: end'
paths=(
	"/${prefix}AGENTS.md"
	"/${prefix}.copier-answers.yml"
	"/${prefix}.pi/"
	"/${prefix}SPEC.md"
	"/${prefix}.review/"
	"/${prefix}TICKET.md"
	"/${prefix}check.sh"
	"/${prefix}tickets.sh"
	"/${prefix}worktree-setup.sh"
)

tmp=$(mktemp "$(dirname "$exclude")/exclude.XXXXXX")
trap 'rm -f "$tmp"' EXIT

# Keep everything outside the marked block, and drop earlier copies of the managed lines (an
# unmarked block written by hand before this script existed).
if [[ -f $exclude ]]; then
	awk -v begin="$begin" -v end="$end" -v list="$(printf '%s\n' "${paths[@]}")" '
		BEGIN { n = split(list, p, "\n"); for (i = 1; i <= n; i++) managed[p[i]] = 1 }
		$0 == begin { skip = 1; next }
		skip && $0 == end { skip = 0; next }
		skip { next }
		$0 in managed { next }
		{ print }
	' "$exclude" >"$tmp"
fi

{
	printf '%s\n' "$begin"
	printf '%s\n' "${paths[@]}"
	printf '%s\n' "$end"
} >>"$tmp"

# Files an earlier template version committed stay tracked; the exclude cannot untrack them.
# `git ls-files` pathspecs are not ignore patterns: strip the leading `/` and run at the root.
for p in "${paths[@]}"; do
	if [[ -n $(git -C "$root" ls-files -- "${p#/}" | head -n 1) ]]; then
		echo "exclude-workflow: $p is tracked; .git/info/exclude does not untrack it" >&2
		break
	fi
done

chmod --reference="$exclude" "$tmp" 2>/dev/null || chmod 644 "$tmp"
mv "$tmp" "$exclude"
trap - EXIT
