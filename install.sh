#!/bin/sh
# Oolha is now called Enbate7. Its installer takes the place of an installed
# Oolha and keeps the settings, history and models.
set -eu
script=$(curl -fsSL https://iknevo.github.io/enbate7/install.sh) || {
  echo "Enbate7: the installer could not be downloaded. Check your connection and try again." >&2
  exit 1
}
printf '%s\n' "$script" | sh -s -- "$@"
