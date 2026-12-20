# One file, two images: the practice "servers" and the control machine.

# ---- node: a server that Ansible manages ----
FROM debian:bookworm-slim AS node
RUN apt-get update \
    && apt-get install -y --no-install-recommends openssh-server python3 python3-apt sudo curl procps iproute2 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --shell /bin/bash deploy \
    && echo "deploy ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/deploy \
    && mkdir -p /run/sshd \
    && echo "AuthorizedKeysFile /keys/id_ed25519.pub .ssh/authorized_keys" > /etc/ssh/sshd_config.d/lab.conf
CMD ["/usr/sbin/sshd", "-D", "-e"]

# ---- control: the machine where you type Ansible commands ----
FROM python:3.12-slim AS control
RUN apt-get update \
    && apt-get install -y --no-install-recommends openssh-client less nano \
    && rm -rf /var/lib/apt/lists/* \
    && pip install --no-cache-dir ansible==14.7.0
# Hide a library warning that would only confuse a beginner
ENV PYTHONWARNINGS="ignore:DSA is deprecated"
# The editor that ansible-vault opens
ENV EDITOR=nano
COPY start-control.sh /usr/local/bin/start-control.sh
RUN chmod +x /usr/local/bin/start-control.sh
WORKDIR /work
CMD ["start-control.sh"]
