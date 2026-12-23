#!/usr/bin/env bash
# Tests md_to_gchat.py. The sed chains it replaced rewrote "#" lines inside code
# blocks and left *italic* as Chat bold.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../md_to_gchat.py"
fail=0

check() { # name input expected
  local got
  got="$(printf '%s\n' "$2" | python3 "$script")"
  if [ "$got" = "$3" ]; then
    echo "ok   $1"
  else
    printf 'FAIL %s\n  expected: %q\n  got:      %q\n' "$1" "$3" "$got"
    fail=1
  fi
}

# shellcheck disable=SC2016  # backticks are Markdown, not command substitution
{
  check "heading" '## Status report' '*Status report*'
  check "heading with bold inside" '# The **big** one' '*The big one*'
  check "bold and italic stay distinct" '**bold** and *italic* and __b2__ and _i2_' '*bold* and _italic_ and *b2* and _i2_'
  check "bold italic" '***both***' '*_both_*'
  check "strikethrough" '~~gone~~' '~gone~'
  check "link" 'See [the **docs**](https://example.com/a_b_c).' 'See <https://example.com/a_b_c|the docs>.'
  check "bold link" '**[docs](https://example.com)**' '*<https://example.com|docs>*'
  check "bare url keeps its characters" 'https://example.com/a*b*c' 'https://example.com/a*b*c'
  check "bold bare url" '**https://x.com** and **https://y.com/a_b**, ok' '*https://x.com* and *https://y.com/a_b*, ok'
  check "link url with parentheses" '[w](https://en.wikipedia.org/wiki/A_(b)) (x)' '<https://en.wikipedia.org/wiki/A_(b)|w> (x)'
  check "backslash escapes are literal" 'a \*lit\* snake\_case \[x\]' 'a *lit* snake_case [x]'
  check "inline code untouched" 'run `ls **/*.md` now' 'run `ls **/*.md` now'
  check "code block untouched, language dropped" $'```bash\n# comment\n- **x**\n```' $'```\n# comment\n- **x**\n```'
  check "arithmetic and identifiers untouched" '2 * 3 * 4 and snake_case_name' '2 * 3 * 4 and snake_case_name'
  check "nested list gets four spaces per level" $'* a\n  * b\n    * c\n* d' $'- a\n    - b\n        - c\n- d'
  check "task list" $'- [ ] todo\n- [x] done' $'- ☐ todo\n- ☑ done'
  check "numbered list and quote kept" $'1. one\n2. two\n\n> quoted' $'1. one\n2. two\n\n> quoted'
  check "table becomes monospace" $'| a | b |\n|---|---|\n| 1 | 2 |' $'```\n| a | b |\n|---|---|\n| 1 | 2 |\n```'
  check "horizontal rule" $'a\n\n---\n\nb' $'a\n\n──────────\n\nb'
  check "blank lines collapse" $'a\n\n\n\nb' $'a\n\nb'
}

# U+E003 is one of the script's own stand-ins; it used to loop forever.
if ! got="$(printf 'a \356\200\203 **b**\n' | timeout 10 python3 "$script")" || [ "$got" != "a  *b*" ]; then
  echo "FAIL private-use character in the input: $got"
  fail=1
fi

warning="$(python3 -c 'print("x" * 32001)' | python3 "$script" 2>&1 >/dev/null || true)"
if ! grep -q '32002 bytes' <<<"$warning"; then
  echo "FAIL oversized message warning"
  fail=1
fi

[ "$fail" -eq 0 ] && echo "PASS: md-to-gchat"
exit "$fail"
