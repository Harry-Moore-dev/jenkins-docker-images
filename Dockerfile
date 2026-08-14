# The Go toolchain is copied from the official image rather than downloaded: it is pinned
# by tag, needs no hand-maintained checksum, and picks up 1.26.x patches on rebuild.
ARG GO_VERSION=1.26
FROM golang:${GO_VERSION}-alpine AS go

FROM jenkins/agent:alpine

USER root

# Define variables
ARG TERRAFORM_VERSION=1.15.8
ENV JENKINS_HOME=/home/jenkins
LABEL org.opencontainers.image.source=https://github.com/Harry-Moore-dev/jenkins-docker-images
LABEL org.opencontainers.image.description="Jenkins agent with Terraform and Go installed"

WORKDIR ${JENKINS_HOME}

# Install dependencies and Terraform
RUN apk add --update --virtual .deps --no-cache gnupg wget unzip \
    && cd /tmp \
    && wget https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_amd64.zip \
    && wget https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_SHA256SUMS \
    && wget https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_SHA256SUMS.sig \
    && wget -qO- https://www.hashicorp.com/.well-known/pgp-key.txt | gpg --import \
    && gpg --verify terraform_${TERRAFORM_VERSION}_SHA256SUMS.sig terraform_${TERRAFORM_VERSION}_SHA256SUMS \
    && grep terraform_${TERRAFORM_VERSION}_linux_amd64.zip terraform_${TERRAFORM_VERSION}_SHA256SUMS | sha256sum -c \
    && unzip /tmp/terraform_${TERRAFORM_VERSION}_linux_amd64.zip -d /tmp \
    && mv /tmp/terraform /usr/local/bin/terraform \
    && rm -f /tmp/terraform_${TERRAFORM_VERSION}_linux_amd64.zip /tmp/terraform_${TERRAFORM_VERSION}_SHA256SUMS /tmp/terraform_${TERRAFORM_VERSION}_SHA256SUMS.sig \
    && apk del .deps

# make is the build interface of the repos this agent serves. gcc and musl-dev are needed
# by `go test -race` — the race detector requires cgo and a C toolchain.
RUN apk add --no-cache make gcc musl-dev

COPY --from=go /usr/local/go /usr/local/go
ENV PATH="${PATH}:/usr/local/go/bin"

# Fail loudly when a go.mod asks for a toolchain this image does not carry, rather than
# silently downloading a different one mid-build.
ENV GOTOOLCHAIN=local

USER jenkins

# Verify installation
RUN terraform --version && go version && make --version
