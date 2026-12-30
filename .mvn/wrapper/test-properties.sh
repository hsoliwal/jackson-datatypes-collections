#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Exercise the project's Unix wrapper using only an isolated local tool directory.
set -eu
shell=$(command -v "${1:-sh}")
dir=$(mktemp -d "${TMPDIR:-/tmp}/wrapper.XXXXXXXX")
dir=$(cd "$dir" && pwd -P)
trap 'rm -rf "$dir"' EXIT
mkdir -p "$dir/.mvn/wrapper" "$dir/tools"
cp "$(dirname "$0")/../../mvnw" "$dir/mvnw"
for tool in uname dirname tr; do
  ln -s "$(command -v "$tool")" "$dir/tools/$tool"
done
cat > "$dir/tools/wget" <<'STUB'
#!/bin/sh
[ "$1" != "--quiet" ] || shift
[ "$#" = 3 ] && [ "$2" = "-O" ] || exit 2
printf '%s\n' "$1" > "$HOME/seen"
printf 'fixture\n' > "$3"
STUB
cat > "$dir/tools/java" <<'STUB'
#!/bin/sh
: > "$HOME/launched"
while [ "$#" -gt 2 ]; do shift; done
[ "$#" = 2 ] && [ "$1" = "-o" ] && [ "$2" = "two words" ]
STUB
chmod +x "$dir/tools/wget" "$dir/tools/java"
cd "$dir"
props=.mvn/wrapper/maven-wrapper.properties
jar=.mvn/wrapper/maven-wrapper.jar
url='file:///offline/wrapper.jar?build=two'
total=0
errors=0

wrapper() {
  rm -f seen launched
  env -i HOME="$dir" PATH="$dir/tools" JAVA_HOME="$dir" JAVACMD="$dir/tools/java" \
    MAVEN_SKIP_RC=1 M2_HOME="$dir" MVNW_REPOURL=file:///fallback \
    "$shell" "$dir/mvnw" -o "two words" >out 2>&1
}

check() {
  total=$((total + 1))
  if ! "$@"; then
    printf 'FAIL %s %s\n' "$1" "${2:-EOF}" >&2
    errors=$((errors + 1))
  fi
}

configured() {
  rm -f "$jar"
  wrapper && [ -f launched ] && [ -f "$jar" ] && [ "$(cat seen)" = "$url" ]
}

fallback() {
  rm -f "$jar"
  wrapper && [ -f launched ] && [ -f "$jar" ] && grep -q '^file:///fallback/' seen
}

for ending in '\n' '\r\n' ''; do
  printf 'ignored=true\nwrapperUrl=%s%b' "$url" "$ending" > "$props"
  check configured "$ending"
done
printf 'wrapperUrl=%s\nwrapperUrl=file:///other' "$url" > "$props"
check configured first-key
printf 'ignored=true' > "$props"
check fallback missing
: > "$props"
check fallback empty
# Editors may pad keys or insert blanks around the equals sign.
for ending in '\n' '\r\n' ''; do
  printf '\twrapperUrl \t=\t %s%b' "$url" "$ending" > "$props"
  check configured padded-url
done
# A blank inside the name must not turn an unrelated property into an override.
printf 'wrapper Url=%s\n' "$url" > "$props"
check fallback split-key
# Properties.store quotes punctuation in URL values. A final '=' belongs to the URL.
for ending in '\n' '\r\n' ''; do
  printf '%s%b' 'wrapperUrl=file\:///offline/wrapper.jar?build\=two' "$ending" > "$props"
  check configured stored-url
done
url='file:///offline/wrapper.jar?build='
for ending in '\n' '\r\n' ''; do
  printf 'wrapperUrl=%s%b' "$url" "$ending" > "$props"
  check configured literal-equals
done
printf '%s\n' 'wrapperUrl=file\:///offline/wrapper.jar?build\=' > "$props"
check configured stored-equals
url='file:///offline/wrapper.jar?X=1!#end'
printf '%s\n' 'wrapperUrl=file\:///offline/wrapper.jar?X\=1\!\#end' > "$props"
check configured stored-punctuation
# An escaped separator belongs to the property name, not the wrapperUrl key.
printf '%s\n' 'wrapperUrl\=file:///other' > "$props"
check fallback escaped-separator
[ "$errors" = 0 ] || exit 1
echo "PASS $total wrapper property cases"
