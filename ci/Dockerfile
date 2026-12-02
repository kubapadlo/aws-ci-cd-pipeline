FROM jenkins/jenkins:lts-jdk21

# konieczne do instalowania poniszych pakietow
USER root

# -------------------------------------------
# Dawanie głównemu jenkinsowi narzędzi

# basic tools
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl jq openssh-client unzip \
 && rm -rf /var/lib/apt/lists/*

# Docker CLI
COPY --from=docker:cli /usr/local/bin/docker /usr/local/bin/docker
COPY --from=docker:cli /usr/local/libexec/docker/cli-plugins/docker-buildx /usr/local/libexec/docker/cli-plugins/docker-buildx

# Terraform 
COPY --from=hashicorp/terraform:1.17.2 /bin/terraform /usr/local/bin/terraform

# AWS CLI
RUN curl -fsSLo /tmp/awscliv2.zip https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip \
 && unzip -q /tmp/awscliv2.zip -d /tmp \
 && /tmp/aws/install \
 && rm -rf /tmp/aws /tmp/awscliv2.zip

# -------------------------------------------

# po konfiguracji powrot do bezpiecznego usera
USER jenkins

# instalacja wtyczek
COPY --chown=jenkins:jenkins plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt
