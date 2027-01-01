#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Exercise the project's Unix wrapper (only-script mode) with an isolated local tool directory.
# Usage from the project root: sh .mvn/wrapper/test-properties.sh [shell]
set -eu
shell=$(command -v "${1:-sh}")
dir=$(mktemp -d "${TMPDIR:-/tmp}/wrapper.XXXXXXXX")
dir=$(cd "$dir" && pwd -P)
trap 'rm -rf "$dir"' EXIT
mkdir -p "$dir/project/.mvn/wrapper" "$dir/tools"
cp "$(dirname "$0")/../../mvnw" "$dir/project/mvnw"

# Each real tool is reached through a small script. A symbolic link would also work on
# Linux, but some Windows shells copy the program away from its libraries instead.
tools='uname dirname basename tr mktemp mkdir rm mv chmod'
if command -v sha256sum >/dev/null 2>&1; then
  tools="$tools sha256sum"
  have_sha=true
else
  have_sha=false
fi
for tool in $tools; do
  path=$(command -v "$tool") || { echo "missing tool: $tool" >&2; exit 2; }
  printf '#!/bin/sh\nexec "%s" "$@"\n' "$path" > "$dir/tools/$tool"
  chmod +x "$dir/tools/$tool"
done

# wget records the URL it was given and writes a fixed archive.
cat > "$dir/tools/wget" <<'STUB'
#!/bin/sh
[ "$1" != "--quiet" ] || shift
[ "$#" = 3 ] && [ "$2" = "-O" ] || exit 2
printf '%s\n' "$1" > "$HOME/seen"
printf 'fixture\n' > "$3"
STUB
# unzip makes the distribution folder the wrapper expects, with a mvn that checks its arguments.
cat > "$dir/tools/unzip" <<'STUB'
#!/bin/sh
[ "$1" != "-q" ] || shift
[ "$#" = 3 ] && [ "$2" = "-d" ] || exit 2
name=${1##*/}
name=${name%.zip}
name=${name%-bin}
mkdir -p "$3/$name/bin"
printf '%s\n' '#!/bin/sh' ': > "$HOME/launched"' \
  '[ "$#" = 2 ] && [ "$1" = "-o" ] && [ "$2" = "two words" ]' > "$3/$name/bin/mvn"
chmod +x "$3/$name/bin/mvn"
STUB
chmod +x "$dir/tools/wget" "$dir/tools/unzip"

cd "$dir/project"
props=.mvn/wrapper/maven-wrapper.properties
dist=org/apache/maven/apache-maven/3.9.11/apache-maven-3.9.11-bin.zip
url=file:///offline/maven2/$dist
other=file:///other/maven2/$dist
total=0
errors=0

wrapper() {
  rm -rf "$dir/.m2" "$dir/seen" "$dir/launched"
  env -i HOME="$dir" PATH="$dir/tools" "$shell" "$dir/project/mvnw" -o "two words" >"$dir/out" 2>&1
}

check() {
  total=$((total + 1))
  if ! "$1"; then
    printf 'FAIL %s %s\n' "$1" "$2" >&2
    errors=$((errors + 1))
  fi
}

# The configured distribution is fetched once and its mvn gets the arguments unchanged.
configured() {
  wrapper && [ -f "$dir/launched" ] && [ "$(cat "$dir/seen")" = "$url" ]
}

# No distributionUrl was read: the wrapper stops before any download.
refused() {
  ! wrapper && [ ! -f "$dir/seen" ] && [ ! -f "$dir/launched" ] &&
    grep -q 'cannot read distributionUrl property' "$dir/out"
}

# An invalid URL is refused before any download, and the message shows the value as read.
invalid_url() {
  ! wrapper && [ ! -f "$dir/seen" ] && [ ! -f "$dir/launched" ] &&
    grep -qF "but found '$url'" "$dir/out"
}

# The distribution was fetched but its checksum did not match: mvn is not started.
checksum_refused() {
  ! wrapper && [ -f "$dir/seen" ] && [ ! -f "$dir/launched" ] &&
    grep -q 'Failed to validate Maven distribution SHA-256' "$dir/out"
}

ending_bytes() {
  case "$1" in
  lf) printf '\\n' ;;
  crlf) printf '\\r\\n' ;;
  none) : ;;
  esac
}

for ending in lf crlf none; do
  e=$(ending_bytes "$ending")
  printf 'wrapperVersion=3.3.4\ndistributionUrl=%s%b' "$url" "$e" > "$props"
  check configured "final-line-$ending"
done
# A later duplicate key wins, as java.util.Properties does.
for ending in lf none; do
  e=$(ending_bytes "$ending")
  printf 'distributionUrl=%s\ndistributionUrl=%s%b' "$other" "$url" "$e" > "$props"
  check configured "last-key-$ending"
done
printf 'wrapperVersion=3.3.4' > "$props"
check refused missing
: > "$props"
check refused empty
# Editors may pad keys or put blanks around the equals sign.
for ending in lf crlf none; do
  e=$(ending_bytes "$ending")
  printf '\tdistributionUrl \t=\t %s%b' "$url" "$e" > "$props"
  check configured "padded-$ending"
done
# A blank inside the name makes it a different key.
printf 'distribution Url=%s\n' "$url" > "$props"
check refused split-key
# java.util.Properties.store escapes ':' and '=' (and '!', '#', '\') in values.
for ending in lf crlf none; do
  e=$(ending_bytes "$ending")
  printf '%s%b' 'distributionUrl=file\:///offline/maven2/'"$dist" "$e" > "$props"
  check configured "stored-url-$ending"
done
url=file:///off=line/maven2/$dist
printf 'distributionUrl=%s\n' "$url" > "$props"
check configured literal-equals
printf '%s\n' 'distributionUrl=file\:///off\=line/maven2/'"$dist" > "$props"
check configured stored-equals
url='file:///off!line#x/maven2/'$dist
printf '%s\n' 'distributionUrl=file\:///off\!line\#x/maven2/'"$dist" > "$props"
check configured stored-punctuation
url='file:///off\line/maven2/'$dist
printf '%s\n' 'distributionUrl=file\:///off\\line/maven2/'"$dist" > "$props"
check configured stored-backslash
# Each escape is decoded once: '\\\:' is an escaped backslash and an escaped colon, so '\:'.
url='file:///off\:line/maven2/'$dist
printf '%s\n' 'distributionUrl=file\:///off\\\:line/maven2/'"$dist" > "$props"
check configured decoded-once
# '\\:' is an escaped backslash and a plain colon, also '\:'. Decoding every '\\' in a first
# pass and '\:' in a second would give ':' here.
url='file:///off\:line/maven2/'$dist
printf '%s\n' 'distributionUrl=file\:///off\\:line/maven2/'"$dist" > "$props"
check configured escaped-backslash-then-colon
# A backslash before any other character is kept as it is.
url='file:///off\xline/maven2/'$dist
printf '%s\n' 'distributionUrl=file\:///off\xline/maven2/'"$dist" > "$props"
check configured other-backslash-kept
# A final '=' belongs to the value, as with java.util.Properties. This URL is then not a
# distribution, and the refusal shows the value with its '='.
url='file:///offline/maven2/x.txt?y='
printf 'distributionUrl=%s\n' "$url" > "$props"
check invalid_url trailing-equals
# An escaped separator belongs to the key, so this is not distributionUrl.
printf '%s\n' 'distributionUrl\=file:///other/maven2/'"$dist" > "$props"
check refused escaped-separator
url=file:///offline/maven2/$dist
if $have_sha; then
  sum=$(printf 'fixture\n' | sha256sum | cut -d' ' -f1)
  for ending in lf crlf none; do
    e=$(ending_bytes "$ending")
    printf 'distributionUrl=%s\n  distributionSha256Sum = %s%b' "$url" "$sum" "$e" > "$props"
    check configured "checksum-$ending"
  done
  # The checksum on a final line without a newline is still enforced.
  printf 'distributionUrl=%s\ndistributionSha256Sum=%064d' "$url" 0 > "$props"
  check checksum_refused checksum-final-wrong
  # A padded checksum key is read too, so a wrong padded checksum is refused.
  for ending in lf crlf none; do
    e=$(ending_bytes "$ending")
    printf 'distributionUrl=%s\n  distributionSha256Sum = %064d%b' "$url" 0 "$e" > "$props"
    check checksum_refused "checksum-padded-wrong-$ending"
  done
else
  echo "SKIP checksum cases: no sha256sum" >&2
fi
if [ "$errors" != 0 ]; then
  printf '%s of %s wrapper property cases failed\n' "$errors" "$total" >&2
  exit 1
fi
echo "PASS $total wrapper property cases"
