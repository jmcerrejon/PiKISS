#!/bin/bash

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/.." && pwd)

cd "$REPO_ROOT" || exit 1

TAP_COUNT=0
FAILURES=0

pass() {
    TAP_COUNT=$((TAP_COUNT + 1))
    printf 'ok %d - %s\n' "$TAP_COUNT" "$1"
}

fail() {
    TAP_COUNT=$((TAP_COUNT + 1))
    FAILURES=$((FAILURES + 1))
    printf 'not ok %d - %s\n' "$TAP_COUNT" "$1"
}

if ! command -v git >/dev/null 2>&1; then
    fail "Git is available"
    exit 1
fi

if ! command -v shellcheck >/dev/null 2>&1; then
    fail "ShellCheck is available"
    exit 1
fi

add_unique_file() {
    candidate=$1
    [ -f "$candidate" ] || return

    for existing in "${SYNTAX_SCRIPTS[@]}"; do
        [ "$existing" = "$candidate" ] && return
    done

    SYNTAX_SCRIPTS+=("$candidate")
}

add_changed_file() {
    candidate=$1
    [ -f "$candidate" ] || return

    for existing in "${CHANGED_SCRIPTS[@]}"; do
        [ "$existing" = "$candidate" ] && return
    done

    CHANGED_SCRIPTS+=("$candidate")
}

collect_changed_paths() {
    while IFS= read -r file; do
        add_changed_file "$file"
    done
}

use_base_ref() {
    local ref
    ref=$1
    BASE_COMMIT=$(git merge-base "$ref" HEAD 2>/dev/null) || return 1
    BASE_DESCRIPTION="$ref merge-base $BASE_COMMIT"
}

SYNTAX_SCRIPTS=()
while IFS= read -r file; do
    add_unique_file "$file"
done < <(git ls-files '*.sh')
add_unique_file "tests/run.sh"

BASE_COMMIT=
BASE_DESCRIPTION="no usable base ref"
for base_ref in origin/master origin/main origin/HEAD master main; do
    if use_base_ref "$base_ref"; then
        break
    fi
done

CHANGED_SCRIPTS=()
if [ -n "$BASE_COMMIT" ]; then
    collect_changed_paths < <(
        git diff --name-only --diff-filter=ACMR "$BASE_COMMIT" HEAD -- '*.sh'
    )
fi
collect_changed_paths < <(git diff --name-only --diff-filter=ACMR -- '*.sh')
collect_changed_paths < <(git diff --cached --name-only --diff-filter=ACMR -- '*.sh')
collect_changed_paths < <(git ls-files --others --exclude-standard -- '*.sh')
add_changed_file "tests/run.sh"

printf '# syntax scope: %d tracked Bash scripts plus tests/run.sh\n' "$(( ${#SYNTAX_SCRIPTS[@]} - 1 ))"
printf '# ratchet scope: %s; plus staged, unstaged, untracked, and tests/run.sh\n' "$BASE_DESCRIPTION"
printf '# ratchet files (%d):' "${#CHANGED_SCRIPTS[@]}"
for file in "${CHANGED_SCRIPTS[@]}"; do
    printf ' %s' "$file"
done
printf '\n'
if [ -z "$BASE_COMMIT" ]; then
    printf '# warning: no usable base ref; this is not a repository-wide clean result\n'
fi

syntax_failures=0
for file in "${SYNTAX_SCRIPTS[@]}"; do
    if ! bash -n "$file"; then
        syntax_failures=$((syntax_failures + 1))
    fi
done

if [ "$syntax_failures" -eq 0 ]; then
    pass "all tracked Bash scripts and tests/run.sh have valid syntax"
else
    fail "$syntax_failures syntax-checked Bash script(s) have invalid syntax"
fi

if shellcheck "${CHANGED_SCRIPTS[@]}"; then
    pass "ShellCheck reports no findings in the ratchet scope"
else
    fail "ShellCheck reports findings in the ratchet scope"
fi

shebang_failures=0
for file in "${CHANGED_SCRIPTS[@]}"; do
    first_line=$(head -n 1 "$file")
    case "$first_line" in
    '#!/bin/bash'|'#! /bin/bash'|'#!/usr/bin/env bash'|'#!/bin/bash -'*|'#! /bin/bash -'*)
        ;;
    *)
        printf '# invalid Bash shebang: %s (%s)\n' "$file" "$first_line"
        shebang_failures=$((shebang_failures + 1))
        ;;
    esac
done

if [ "$shebang_failures" -eq 0 ]; then
    pass "ratchet-scope Bash scripts expose a Bash shebang"
else
    fail "$shebang_failures ratchet-scope Bash script(s) lack a valid shebang"
fi

helper_load_failures=0
for file in "${CHANGED_SCRIPTS[@]}"; do
    [ "$file" = "scripts/helper.sh" ] && continue
    [ "$file" = "tests/run.sh" ] && continue

    if grep -Eq '(install_script_message|exit_message|install_packages_if_missing|download_and_extract|generate_icon|check_board)' "$file" &&
        ! grep -Eq '^[[:space:]]*(\.|source)[[:space:]]+.*helper\.sh' "$file"; then
        printf '# helper use without an explicit loader: %s\n' "$file"
        helper_load_failures=$((helper_load_failures + 1))
    fi
done

if [ "$helper_load_failures" -eq 0 ]; then
    pass "ratchet-scope helper-using scripts include an explicit helper loader"
else
    fail "$helper_load_failures helper-using script(s) do not load helper.sh explicitly"
fi

safeguard_failures=0
for file in "${CHANGED_SCRIPTS[@]}"; do
    loader=$(grep -nEm1 '^[[:space:]]*(\.|source)[[:space:]]+.*helper\.sh' "$file" || true)
    check=$(grep -nEm1 '^[[:space:]]*check_board([[:space:]]|$)' "$file" || true)
    [ -z "$check" ] && continue

    if [ -z "$loader" ] || [ "${loader%%:*}" -ge "${check%%:*}" ]; then
        printf '# check_board safeguard does not follow an explicit helper loader: %s\n' "$file"
        safeguard_failures=$((safeguard_failures + 1))
    fi
done

if [ "$safeguard_failures" -eq 0 ]; then
    pass "ratchet-scope check_board safeguards follow helper loading"
else
    fail "$safeguard_failures top-level safeguard(s) cannot be statically verified"
fi

TEST_HOME=$(mktemp -d "$REPO_ROOT/.pikiss-test-home.XXXXXX") || exit 1
trap 'rm -rf "$TEST_HOME"' EXIT
trap 'exit 1' HUP INT TERM

STUB_DIR="$TEST_HOME/bin"
mkdir -p "$STUB_DIR"

printf '%s\n' '#!/bin/bash' 'printf "bookworm\n"' >"$STUB_DIR/lsb_release"
printf '%s\n' '#!/bin/bash' 'exit 0' >"$STUB_DIR/tput"
printf '%s\n' '#!/bin/bash' 'printf "01234567\n"' >"$STUB_DIR/openssl"
printf '%s\n' '#!/bin/bash' 'printf "20260101_000000\n"' >"$STUB_DIR/date"
chmod +x "$STUB_DIR/lsb_release" "$STUB_DIR/tput" "$STUB_DIR/openssl" "$STUB_DIR/date"

if HOME="$TEST_HOME" PATH="$STUB_DIR:$PATH" "$BASH" -s -- "$REPO_ROOT" <<'HELPER_SPECS'
cd "$1" || exit 1
. ./scripts/helper.sh
failures=0

expect_success() {
    name=$1
    shift
    if "$@"; then
        printf "ok - helper: %s\n" "$name"
    else
        printf "not ok - helper: %s\n" "$name"
        failures=$((failures + 1))
    fi
}

expect_failure() {
    name=$1
    shift
    if "$@"; then
        printf "not ok - helper: %s\n" "$name"
        failures=$((failures + 1))
    else
        printf "ok - helper: %s\n" "$name"
    fi
}

expect_output() {
    name=$1
    expected=$2
    shift 2
    actual=$("$@")
    if [ "$actual" = "$expected" ]; then
        printf "ok - helper: %s\n" "$name"
    else
        printf "not ok - helper: %s (expected %s, got %s)\n" "$name" "$expected" "$actual"
        failures=$((failures + 1))
    fi
}

expect_success "is_integer accepts integers" is_integer 42
expect_failure "is_integer rejects decimals" is_integer 3.14
expect_success "is_URL accepts HTTPS" is_URL "https://example.com/archive.tar.gz"
expect_failure "is_URL rejects non-HTTP schemes" is_URL "ftp://example.com/archive.tar.gz"
expect_output "get_file_name_from_path strips ?dl=0" "archive.tar.gz" \
    get_file_name_from_path "https://example.com/files/archive.tar.gz?dl=0"
expect_output "get_file_name_from_path preserves plain names" "archive.tar.gz" \
    get_file_name_from_path "https://example.com/files/archive.tar.gz"

exit "$failures"
HELPER_SPECS
then
    pass "deterministic helper behavior specs"
else
    fail "deterministic helper behavior specs failed"
fi

printf '1..%d\n' "$TAP_COUNT"
exit "$FAILURES"
