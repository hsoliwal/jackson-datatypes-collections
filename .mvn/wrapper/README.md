<!-- SPDX-License-Identifier: Apache-2.0 -->
# Maven wrapper property tests

The Unix launcher reads a final `wrapperUrl` even if there is no newline after the value.
It keeps the first matching key and treats CRLF as a line ending.
Run `sh .mvn/wrapper/test-properties.sh` from the project root. Pass a shell name to
select another interpreter, for example `sh .mvn/wrapper/test-properties.sh bash`.

The test uses a temporary project and local substitutes for wget and Java. It checks
LF, CRLF, a final property without a newline, duplicate keys, fallback configuration
and argument forwarding. No Maven distribution or network connection is required.

## Spaces around the equals sign

The Unix wrapper also accepts spaces and tabs before a key and on either side
of `=`, so `wrapperUrl = file:///build/wrapper.jar` works. A space inside a key
still makes it a different name. The tests above exercise these cases with
both line endings and a final line without a newline.

This follows the key formatting change in
[Apache Maven Wrapper #417](https://github.com/apache/maven-wrapper/pull/417).
The wrapper keeps its existing version and handling of duplicate keys.

## URL values written by Java

`java.util.Properties.store` escapes punctuation in a URL. The Unix launcher
accepts the escaped form `wrapperUrl=file\:///offline/wrapper.jar?build\=two` and the plain
form `wrapperUrl=file:///offline/wrapper.jar?build=two`. The offline tests exercise
both forms and a final line without a newline.

A query parameter can also be empty. For example, `?build=` keeps its final `=`.
This follows the URL behavior described in
[Apache Maven Wrapper #504](https://github.com/apache/maven-wrapper/pull/504).
Use single-line properties with an equals sign. Unicode escape decoding
and line continuations are outside this test.
