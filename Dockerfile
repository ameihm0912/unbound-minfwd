FROM ubuntu:24.04 AS base

RUN apt-get update && \
	apt-get upgrade -y && \
	apt-get install -y --no-install-recommends \
		ca-certificates libevent-2.1-7t64 libexpat1 libssl3t64 && \
	rm -rf /var/lib/apt/lists/*

FROM base AS builder

ARG UNBOUND_VERSION=1.26.2
ARG UNBOUND_SHA256=d8ee7aa6bbb3ff1be7d9e57637d0d0ec2f18273a8efff1a0afe2c665858b96f7

WORKDIR /root
RUN apt-get update && \
	apt-get install -y --no-install-recommends \
		build-essential curl libevent-dev libexpat-dev libssl-dev && \
	rm -rf /var/lib/apt/lists/*
RUN curl -fsSLO "https://nlnetlabs.nl/downloads/unbound/unbound-${UNBOUND_VERSION}.tar.gz" && \
	echo "${UNBOUND_SHA256}  unbound-${UNBOUND_VERSION}.tar.gz" | sha256sum -c - && \
	tar -zxf "unbound-${UNBOUND_VERSION}.tar.gz" && \
	cd "unbound-${UNBOUND_VERSION}" && \
	./configure --with-libexpat=/usr --with-libevent --with-ssl && \
	make && make install

COPY src/unbound-harness /root/unbound-harness
RUN cd unbound-harness && make clean && make

FROM base AS final
COPY --from=builder /usr/local/sbin/unbound /usr/local/sbin/unbound
COPY --from=builder /usr/local/sbin/unbound-anchor /usr/local/sbin/unbound-anchor
COPY --from=builder /usr/local/lib/libunbound.so.8.1.41 /usr/local/lib/
COPY --from=builder /root/unbound-harness/unbound-harness /usr/local/sbin/unbound-harness
RUN mkdir -p /usr/local/etc/unbound/unbound.conf.d \
	/var/lib/unbound && \
	useradd -s /usr/sbin/nologin unbound && \
	chown -R unbound:unbound /var/lib/unbound && \
	ldconfig
COPY etc/unbound.conf /usr/local/etc/unbound/unbound.conf
COPY etc/unbound.conf.d/* /usr/local/etc/unbound/unbound.conf.d/
COPY entrypoint.sh /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
