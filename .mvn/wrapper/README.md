<!-- SPDX-License-Identifier: Apache-2.0 -->
# Maven wrapper property tests

The Unix launcher `mvnw` (Maven Wrapper 3.3.4, `only-script` mode) reads
`distributionUrl` and `distributionSha256Sum` from `.mvn/wrapper/maven-wrapper.properties`.
It also reads a final property that has no newline after it, and it treats CRLF as
a line ending. When a key appears twice, the later one wins, as with
`java.util.Properties`; that is the wrapper's existing behavior.

Run `sh .mvn/wrapper/test-properties.sh` from the project root. Pass a shell name to
select another interpreter, for example `sh .mvn/wrapper/test-properties.sh bash`.

The test uses a temporary project and local stand-ins for wget, unzip and the
downloaded `mvn`. It checks LF, CRLF and a final property without a newline, duplicate
keys, a file without `distributionUrl` and an empty file, and argument forwarding. It
also checks that a right checksum is accepted and a wrong one refused, including on a
final line without a newline and with a padded key. A missing properties file is not
tested. No Maven distribution or network connection is needed. The checksum cases need
`sha256sum` and are skipped with a message when it is not installed.

## Spaces around the equals sign

The launcher also accepts spaces and tabs before a key and on either side of
`=`, so `distributionUrl = https://repo.maven.apache.org/...` works. A space inside a
key still makes it a different name. The value keeps any later `=`.

This follows the key formatting change in
[Apache Maven Wrapper #417](https://github.com/apache/maven-wrapper/pull/417).
The wrapper keeps its version and its handling of duplicate keys.

## URL values written by Java

`java.util.Properties.store` escapes punctuation in a value. The launcher
accepts the escaped form `distributionUrl=https\://repo.maven.apache.org/...` as well
as the plain form, and decodes `\:`, `\=`, `\!`, `\#` and `\\`, each once, so `\\:`
becomes `\:`. Any other backslash is kept as it is. A final `=` of a value is kept too,
as with `java.util.Properties`. The launcher cannot use such a URL, so it refuses it; the
refusal message shows the value as read, with its `=`, and the test checks that message.
This follows the URL behavior described in
[Apache Maven Wrapper #504](https://github.com/apache/maven-wrapper/pull/504).
Use single-line properties with an equals sign. Unicode escapes and line
continuations are outside this test.

## History

This fork first fixed the same property reading in the older wrapper script,
which read `wrapperUrl`. That script was later replaced by Maven Wrapper 3.3.4,
which had the same gaps. The fix and its tests were carried over to the new
script's `distributionUrl` and `distributionSha256Sum`.
