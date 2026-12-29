# This is an example of how to use gosu and entrypoint to sort out UID and GID
# for the user in the image
FROM debian:trixie-20261218-slim

# Defaults for base image
ARG DKR_USER_UID=1000
ARG DKR_USER_GID=1000
# default user
ARG DKR_USER_NAME=rabbit

# entrypoint script
COPY entrypoint.sh /usr/local/bin/entrypoint.sh

RUN DEBIAN_FRONTEND=noninteractive \
    apt -y update \
    && apt-get install -y --no-install-recommends \
    gosu \
    # coreutils only for whoami command, this can be removed
    coreutils \
    # Do not use dash, make /bin/sh symlink to bash instead of dash:
    && echo "dash dash/sh boolean false" | debconf-set-selections \
    && DEBIAN_FRONTEND=noninteractive dpkg-reconfigure dash \
    # Add a new user with the default specified UID and GID
    && groupadd --gid ${DKR_USER_GID} ${DKR_USER_NAME} \
    && useradd --uid ${DKR_USER_UID} --gid ${DKR_USER_GID} --create-home --shell /bin/bash ${DKR_USER_NAME} \
    # make the entrypoint script executable
    && chmod +x /usr/local/bin/entrypoint.sh \
    # clear out the cache
    && apt-get clean

USER root
WORKDIR /workspace
SHELL ["/usr/bin/bash", "-c"]
ENV DKR_USER_NAME=${DKR_USER_NAME}
ENV HOME="/home/${DKR_USER_NAME}"
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["/usr/bin/bash"]
