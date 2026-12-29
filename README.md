# Docker entrypoint UID/GID example

This example shows how to make a container user use host UID/GID values that
differ from the image defaults.

The repository contains two entrypoint stages:

* `entrypoint.sh` updates the container user's UID and primary GID, changes
  ownership of the user's home directory, and drops privileges with `gosu`.
* `derived-entrypoint.sh` reads host UID/GID values from a generated
  configuration file and delegates to `entrypoint.sh`.

## Build the base image

The base image creates `rabbit` with default UID/GID values of `1000`.

```shell
docker build \
  --build-arg DKR_USER_UID=1000 \
  --build-arg DKR_USER_GID=1000 \
  -t base-image-example .
```

Docker starts the container as root, but the entrypoint changes to `rabbit`
before running the requested command:

```shell
docker run --rm base-image-example whoami
docker run --rm base-image-example id
```

## Override UID/GID at container startup

Set both values through environment variables:

```shell
docker run --rm \
  --env HOST_UID="$(id -u)" \
  --env HOST_GID="$(id -g)" \
  base-image-example id
```

To remap both host IDs, provide both variables. A missing value falls back to
the container user's existing UID or GID. Setting one value to `0` is not
supported unless the other is also `0`, which selects direct root execution.

## Use the base image in a dev container

Generate `.dev-user-id` on the host:

```shell
./generate-user-ids.sh
```

The file contains:

```text
HOST_UID=<host uid>
HOST_GID=<host gid>
```

The file is copied into the derived image at `/etc/.dev-user-id` by
`Dockerfile-derived`.

The derived devcontainer configuration must:

```json
{
  "overrideCommand": false,
  "remoteUser": "rabbit",
  "build": {
    "dockerfile": "${localWorkspaceFolder}/Dockerfile-derived"
  }
}
```

* `remoteUser` tells VS Code to run the terminal and extensions as `rabbit`.
* `overrideCommand: false` preserves the image entrypoint. Otherwise, the
  devcontainer CLI replaces the entrypoint startup behavior.
* `updateRemoteUserUID` is disabled because this repository performs UID/GID
  remapping through `entrypoint.sh`.

The derived image also needs a long-running command:

```dockerfile
ENTRYPOINT ["/usr/local/bin/derived-entrypoint.sh"]
CMD ["sleep", "infinity"]
```

An entrypoint that ultimately runs `bash` without a command or interactive
terminal can cause PID 1 to exit, stopping the container immediately.
`sleep infinity` keeps the container running after the entrypoint drops
privileges and starts `rabbit`.

## Build and verify

1. Generate the host ID file.
2. Build the base image.
3. Run **Dev Containers: Rebuild Container**.
4. Open a terminal in the container.

Verify the result:

```shell
id
```

The UID and GID should match the host values written to `.dev-user-id`.

## Running as root

Set both values to `0` to run the original container command directly as root:

```shell
docker run --rm \
  --env HOST_UID=0 \
  --env HOST_GID=0 \
  base-image-example id
```

The entrypoint rejects configurations that set only one value to `0`.
