#!/bin/sh
# Create a no-op at the path _quarto.yml names under project: post-render:.
# The real dark-mode contrast check lives in another repository and runs on
# local renders only; a CI runner has no such file, so quarto would fail
# without this stub. CONTRAST_STUB_PATH overrides the target (used by tests).
set -eu

DEFAULT=/Users/johngavin/docs_gh/llm/.claude/scripts/quarto_post_render_contrast.sh

if [ "${1:-}" = "--print-default" ]; then
  printf '%s\n' "$DEFAULT"
  exit 0
fi

target="${CONTRAST_STUB_PATH:-$DEFAULT}"
dir=$(dirname "$target")

if ! mkdir -p "$dir" 2>/dev/null; then
  sudo mkdir -p "$dir"
  sudo chown "$(id -u)" "$dir"
fi
printf '#!/bin/sh\nexit 0\n' > "$target"
chmod +x "$target"
