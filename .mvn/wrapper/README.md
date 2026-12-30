<!-- SPDX-License-Identifier: Apache-2.0 -->
# Maven wrapper property tests

The Unix launcher reads a final `wrapperUrl` even if there is no newline after the value.
It keeps the first matching key and treats CRLF as a line ending.
Run `sh .mvn/wrapper/test-properties.sh` from the project root. Pass a shell name to
select another interpreter, for example `sh .mvn/wrapper/test-properties.sh bash`.

The test uses a temporary project and local substitutes for wget and Java. It checks
LF, CRLF, a final property without a newline, duplicate keys, fallback configuration
and argument forwarding. No Maven distribution or network connection is required.
