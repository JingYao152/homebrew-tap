#!/usr/bin/env bash
set -euo pipefail

SCRIPT_PATH="$0"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CASK_FILE="${ROOT_DIR}/Casks/auracursor.rb"
VERSION=""
SHA256=""
NOTARIZED="false"
SELF_TEST=0

usage()
{
  cat <<'USAGE'
Usage:
  ./scripts/update-cask.sh --version <X.Y,Z> --sha256 <64-lowercase-hex> [--notarized true|false] [--cask-file <path>]
  ./scripts/update-cask.sh --self-test

Options:
  --version <X.Y,Z>     Homebrew Cask CSV version (e.g. 0.2,1 for tag v0.2-b1)
  --sha256 <hex>        64-character lowercase hexadecimal SHA-256 digest
  --notarized <bool>    true or false (default: false; removes unnotarized caveats when true)
  --cask-file <path>    Target Cask file path (default: Casks/auracursor.rb)
  --self-test           Run offline round-trip & security validation suite
  -h, --help            Show this help message
USAGE
}

while [[ $# -gt 0 ]]
do
  case "$1" in
    --version)
      [[ $# -ge 2 ]] || {
        echo "Error: --version requires a value." >&2
        exit 1
      }
      VERSION="$2"
      shift 2
      ;;
    --sha256)
      [[ $# -ge 2 ]] || {
        echo "Error: --sha256 requires a value." >&2
        exit 1
      }
      SHA256="$2"
      shift 2
      ;;
    --notarized)
      [[ $# -ge 2 ]] || {
        echo "Error: --notarized requires a value." >&2
        exit 1
      }
      NOTARIZED="$2"
      shift 2
      ;;
    --cask-file)
      [[ $# -ge 2 ]] || {
        echo "Error: --cask-file requires a value." >&2
        exit 1
      }
      CASK_FILE="$2"
      shift 2
      ;;
    --self-test)
      SELF_TEST=1
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      echo "Error: Unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

apply_update()
{
  local target_file="$1"
  local ver="$2"
  local sha="$3"
  local notarized_flag="$4"

  /usr/bin/python3 - "${target_file}" "${ver}" "${sha}" "${notarized_flag}" <<'PY'
import os
import re
import sys
import tempfile

target_file, ver, sha, notarized_flag = sys.argv[1:5]

if not re.fullmatch(r"[0-9]+\.[0-9]+(?:\.[0-9]+)?,[0-9]+", ver):
    sys.stderr.write(f"Error: Invalid --version '{ver}' (expected <MAJOR>.<MINOR>[.<PATCH>],<BUILD>).\n")
    sys.exit(1)

if not re.fullmatch(r"[0-9a-f]{64}", sha):
    sys.stderr.write("Error: Invalid --sha256 (expected 64 lowercase hexadecimal characters).\n")
    sys.exit(1)

if notarized_flag not in ("true", "false"):
    sys.stderr.write(f"Error: Invalid --notarized '{notarized_flag}' (expected 'true' or 'false').\n")
    sys.exit(1)

if not os.path.isfile(target_file):
    sys.stderr.write(f"Error: Cask file not found: {target_file}\n")
    sys.exit(1)

with open(target_file, "r", encoding="utf-8") as fh:
    content = fh.read()

content, n_ver = re.subn(
    r'(^\s*version\s+)"[^"]+"',
    rf'\1"{ver}"',
    content,
    count=1,
    flags=re.MULTILINE,
)
if n_ver != 1:
    sys.stderr.write("Error: Failed to locate unique `version` stanza in Cask.\n")
    sys.exit(1)

content, n_sha = re.subn(
    r'(^\s*sha256\s+)"[^"]+"',
    rf'\1"{sha}"',
    content,
    count=1,
    flags=re.MULTILINE,
)
if n_sha != 1:
    sys.stderr.write("Error: Failed to locate unique `sha256` stanza in Cask.\n")
    sys.exit(1)

# Strip any existing caveats <<~EOS ... EOS block cleanly before `end`
content = re.sub(
    r"\n\n  caveats <<~EOS\n.*?\n  EOS(?=\nend\s*\Z)",
    "",
    content,
    flags=re.DOTALL,
)

caveats_block = (
    "\n\n  caveats <<~EOS\n"
    "    AuraCursor #{version.csv.first}-b#{version.csv.second} is currently distributed without Apple notarization.\n"
    "    If macOS Gatekeeper blocks first launch, clear the quarantine attribute once:\n"
    '      xattr -cr "#{appdir}/AuraCursor.app"\n'
    "  EOS"
)

if notarized_flag == "false":
    content, n_end = re.subn(r"\nend\s*\Z", caveats_block + "\nend\n", content, count=1)
    if n_end != 1:
        sys.stderr.write("Error: Failed to locate closing `end` in Cask.\n")
        sys.exit(1)
else:
    content = re.sub(r"\n+end\s*\Z", "\nend\n", content, count=1)

if "\n\n\n" in content or re.search(r"\n\nend\s*\Z", content):
    sys.stderr.write("Error: Whitespace invariant violated in generated Cask.\n")
    sys.exit(1)

parent_dir = os.path.dirname(os.path.abspath(target_file))
fd, tmp_path = tempfile.mkstemp(prefix=".auracursor.rb.", dir=parent_dir)
try:
    with os.fdopen(fd, "w", encoding="utf-8") as out:
        out.write(content)
    os.replace(tmp_path, target_file)
except Exception:
    if os.path.exists(tmp_path):
        os.unlink(tmp_path)
    raise
PY

  if command -v ruby >/dev/null 2>&1
  then
    ruby -c "${target_file}" >/dev/null
  else
    brew ruby -e 'RubyVM::InstructionSequence.compile_file(ARGV[0])' "${target_file}" >/dev/null
  fi
}

run_self_test()
{
  local tmp_dir sample_file passed=0
  tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/homebrew-tap-selftest.XXXXXX")"
  # shellcheck disable=SC2064
  trap "rm -rf '${tmp_dir}'" RETURN
  sample_file="${tmp_dir}/auracursor.rb"
  cp "${CASK_FILE}" "${sample_file}"

  local sha_a="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  local sha_b="bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
  local orig_ver orig_sha orig_notarized="true"
  orig_ver="$(sed -nE 's/^[[:space:]]*version[[:space:]]+"([^"]+)".*/\1/p' "${CASK_FILE}" | head -n 1)"
  orig_sha="$(sed -nE 's/^[[:space:]]*sha256[[:space:]]+"([^"]+)".*/\1/p' "${CASK_FILE}" | head -n 1)"
  if grep -Fq 'caveats <<~EOS' "${CASK_FILE}"
  then
    orig_notarized="false"
  fi

  # 1. Round-trip false -> true -> baseline with Ruby syntax & whitespace assertions
  "${SCRIPT_PATH}" --cask-file "${sample_file}" --version "0.3,1" --sha256 "${sha_a}" --notarized false
  grep -Fq 'version "0.3,1"' "${sample_file}"
  grep -Fq "sha256 \"${sha_a}\"" "${sample_file}"
  grep -Fq 'caveats <<~EOS' "${sample_file}"
  passed=$((passed + 1))

  "${SCRIPT_PATH}" --cask-file "${sample_file}" --version "1.0,1" --sha256 "${sha_b}" --notarized true
  grep -Fq 'version "1.0,1"' "${sample_file}"
  grep -Fq "sha256 \"${sha_b}\"" "${sample_file}"
  if grep -Fq 'caveats' "${sample_file}"
  then
    echo "[SELF-TEST FAIL] caveats block was not removed under --notarized true" >&2
    exit 1
  fi
  passed=$((passed + 1))

  "${SCRIPT_PATH}" --cask-file "${sample_file}" --version "${orig_ver}" --sha256 "${orig_sha}" --notarized "${orig_notarized}"
  cmp -s "${CASK_FILE}" "${sample_file}" || {
    echo "[SELF-TEST FAIL] Round-trip did not reproduce byte-identical baseline Cask" >&2
    diff -u "${CASK_FILE}" "${sample_file}" >&2
    exit 1
  }
  passed=$((passed + 1))

  expect_fail()
  {
    local label="$1"
    shift
    if "${SCRIPT_PATH}" --cask-file "${sample_file}" "$@" >/dev/null 2>&1
    then
      echo "[SELF-TEST FAIL] Expected failure for: ${label}" >&2
      exit 1
    fi
    passed=$((passed + 1))
  }

  expect_fail "uppercase sha256" --version "0.2,1" --sha256 "14760DD96D43188C2E12DF89376ECAD40078B347A90C43A8B64C83D2047B763B"
  expect_fail "short sha256" --version "0.2,1" --sha256 "14760dd9"
  expect_fail "bad version without comma" --version "0.2-b1" --sha256 "${sha_a}"
  expect_fail "command injection in version" --version '0.2,1"; system("id"); "' --sha256 "${sha_a}"
  # shellcheck disable=SC2016
  expect_fail "command injection in sha256" --version "0.2,1" --sha256 '$(id)aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
  expect_fail "invalid notarized enum" --version "0.2,1" --sha256 "${sha_a}" --notarized "maybe"

  echo "[PASS] scripts/update-cask.sh --self-test (${passed}/9 cases passed)"
}

if [[ "${SELF_TEST}" -eq 1 ]]
then
  run_self_test
  exit 0
fi

if [[ -z "${VERSION}" || -z "${SHA256}" ]]
then
  echo "Error: Both --version and --sha256 are required." >&2
  usage >&2
  exit 1
fi

apply_update "${CASK_FILE}" "${VERSION}" "${SHA256}" "${NOTARIZED}"
echo "Updated ${CASK_FILE} -> version \"${VERSION}\", notarized=${NOTARIZED}"
