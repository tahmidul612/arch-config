# Opt out of usage telemetry in CLI tools that honour these variables.
# DO_NOT_TRACK is the cross-tool convention (consoledonottrack.com): Impeccable, Herdr and others read it.
# DISABLE_TELEMETRY covers tools that use their own name for it, such as Modern Web Guidance (Google Chrome).
set -gx DO_NOT_TRACK 1
set -gx DISABLE_TELEMETRY 1
