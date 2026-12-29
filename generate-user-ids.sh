#!/usr/bin/env bash
# Exit on error
set -euo pipefail


user_id_file=".dev-user-id"
rm -rf "${user_id_file}"

cat <<EOF > "${user_id_file}"
# ATTENTION!
# Automatically generated file. Do not edit directly.

# user for docker image
HOST_UID=$(id -u)
HOST_GID=$(id -g)

EOF
