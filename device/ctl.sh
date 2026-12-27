#!/bin/sh
set -eu
umask 077
cd /data/bin/qp-matter
set -a
. ./config.env
set +a
export QP_LOG_LEVEL=warn
exec ./node --max-old-space-size=96 ./qp-ctl.mjs "$@"
