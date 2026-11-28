---
description: Debug a failure with logcut and treecut
---
<!-- managed by agentcut -->
Investigate $ARGUMENTS:
1. Slice the failing command output or log file with `logcut` (`slice`, `test`, or `build`) to get redacted errors and surviving app frames.
2. Take the surviving symbols and each `path:line` reference from that report.
3. Call `treecut slice_symbol` on those symbols to see their definitions and callers.
4. Propose the smallest fix that makes the failing case pass, and add a test.
