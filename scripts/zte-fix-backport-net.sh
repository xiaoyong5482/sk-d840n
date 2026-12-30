#!/bin/sh
# Guard OpenWrt backports' SOCKWQ_ASYNC_* aliases on Linux >= 7.3.
# Kernel 7.3 removed the legacy SOCK_ASYNC_NOSPACE / SOCK_ASYNC_WAITDATA
# enum values, so backports' unguarded aliases break net/mac80211 builds.
# Usage: zte-fix-backport-net.sh <backports-src-dir>
d="$1"
f="$d/backport-include/linux/net.h"
[ -f "$f" ] || exit 0
python3 - "$f" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
if 'SOCK_ASYNC_NOSPACE' not in s:
    print('backport net.h: alias already absent, nothing to do')
    raise SystemExit(0)
s = s.replace('#ifndef SOCKWQ_ASYNC_NOSPACE', '#if LINUX_VERSION_IS_LESS(7,3,0)')
s = s.replace('#ifndef SOCKWQ_ASYNC_WAITDATA', '#if LINUX_VERSION_IS_LESS(7,3,0)')
if '#include <linux/version.h>' not in s:
    s = s.replace('#include_next <linux/net.h>', '#include <linux/version.h>\n#include_next <linux/net.h>', 1)
open(p, 'w').write(s)
print('backport net.h: guarded SOCKWQ_ASYNC_* aliases for Linux >= 7.3')
PY
exit 0
