#!/usr/bin/env bash
set -euo pipefail
tar -czf "$2/backup-$(date +%F).tar.gz" -C "$1" .
