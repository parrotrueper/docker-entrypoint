#!/usr/bin/env bash

# Exit on error, unset variables and pipeline failures.
set -eEuo pipefail

cfg_file="${DEV_USER_ID_FILE:-/etc/.dev-user-id}"
user_name="${DKR_USER_NAME:?DKR_USER_NAME is not set}"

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

# Fall back to the container user's existing UID/GID.
HOST_UID="${HOST_UID:-$(id -u "${user_name}")}"
HOST_GID="${HOST_GID:-$(id -g "${user_name}")}"

# Require UID and GID zero to be specified together.
if [[ "${HOST_UID}" == "0" || "${HOST_GID}" == "0" ]]; then
    if [[ "${HOST_UID}" != "0" || "${HOST_GID}" != "0" ]]; then
        echo "ERROR: HOST_UID and HOST_GID must both be zero for root execution." >&2
        exit 1
    fi

    # Root execution is only possible if the entrypoint runs as root.
    if [[ "$(id -u)" != "0" ]]; then
        echo "ERROR: Cannot execute as root from a non-root entrypoint." >&2
        exit 1
    fi

    # CI execution: run directly as root.
    exec "$@"
fi

# Determine the user's primary group and home directory.
group_name="$(id -gn "${user_name}")"
user_home="$(getent passwd "${user_name}" | cut -d: -f6)"

# Capture the original UID/GID before making changes.
current_uid="$(id -u "${user_name}")"
current_gid="$(id -g "${user_name}")"

# Check for conflicting UID.
if [[ "${current_uid}" != "${HOST_UID}" ]]; then
    existing_user="$(getent passwd "${HOST_UID}" || true)"

    if [[ -n "${existing_user}" ]]; then
        echo "ERROR: UID ${HOST_UID} is already assigned to another user." >&2
        exit 1
    fi
fi

# Check for conflicting GID.
if [[ "${current_gid}" != "${HOST_GID}" ]]; then
    existing_group="$(getent group "${HOST_GID}" || true)"

    if [[ -n "${existing_group}" ]]; then
        echo "ERROR: GID ${HOST_GID} is already assigned to another group." >&2
        exit 1
    fi
fi

# Track whether either ID changes.
uid_changed=false
gid_changed=false

# Update the primary group ID if necessary.
if [[ "${current_gid}" != "${HOST_GID}" ]]; then
    groupmod --gid "${HOST_GID}" "${group_name}"
    gid_changed=true
fi

# Update the user ID if necessary.
if [[ "${current_uid}" != "${HOST_UID}" ]]; then
    usermod --uid "${HOST_UID}" "${user_name}"
    uid_changed=true
fi

# Update ownership only when necessary.
if [[ -n "${user_home}" && -d "${user_home}" ]]; then

    if [[ "${uid_changed}" == true ]]; then
        # Change ownership only for files with the original UID.
        find "${user_home}" -xdev \
-uid "${current_uid}" \
            -exec chown -h "${HOST_UID}" {} +
    fi

    if [[ "${gid_changed}" == true ]]; then
        # Change group ownership only for files with the original GID.
        find "${user_home}" -xdev \
            -gid "${current_gid}" \
            -exec chgrp -h "${HOST_GID}" {} +
    fi
fi

# Drop root privileges and execute the requested command.
exec gosu "${user_name}" "$@"
