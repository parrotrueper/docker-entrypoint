#!/usr/bin/env bash

# Exit on error, unset variables and pipeline failures.
set -eEuo pipefail

# file with the host IDs
cfg_file="${DEV_USER_ID_FILE:-/etc/.dev-user-id}"
# original entrypoint file
orig_entrypoint="${DEV_ORIG_ENTRYPOINT:-/usr/local/bin/entrypoint.sh}"

# Read the configuration without executing it as shell code.
if [[ -f "${cfg_file}" ]]; then
    while IFS='=' read -r key value || [[ -n "${key}" ]]; do
        case "${key}" in
            HOST_UID)
                # Explicit environment variables take precedence.
                HOST_UID="${HOST_UID:-${value}}"
                ;;
            HOST_GID)
                HOST_GID="${HOST_GID:-${value}}"
                ;;
            ""|\#*)
                # Ignore empty lines and comments.
                ;;
            *)
                echo "ERROR: Unknown configuration key ${key}" >&2
                exit 1
                ;;
        esac
    done < "${cfg_file}"
fi

# Validate UID/GID independently, if defined.
for name in HOST_UID HOST_GID; do
    value="${!name:-}"

    if [[ -n "${value}" ]]; then
        if ! [[ "${value}" =~ ^[0-9]+$ ]]; then
            echo "ERROR: ${name} must be a non-negative integer." >&2
            exit 1
        fi

        export "${name?}"
    fi
done

# Delegate to the original entrypoint.
exec "${orig_entrypoint}" "$@"