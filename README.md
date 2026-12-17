This is a container of MMODA frontend.

PHP 7.4 is end-of-life. The Apache-handler backport is unofficial and fixes
only CVE-2026-151113 and CVE-2026-150630, not other PHP vulnerabilities.
With this backport, `exit()` in a script included via `virtual()` or SSI also
stops the including script. Migration to a supported PHP release is recommended.
