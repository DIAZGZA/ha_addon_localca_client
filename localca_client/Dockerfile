ARG BUILD_FROM
FROM ${BUILD_FROM}

# openssh/scp para hablar con el router, openssl para leer/convertir certificados
RUN apk add --no-cache \
      openssh-client \
      sshpass \
      openssl \
      coreutils \
      bash \
      jq \
      ca-certificates

COPY run.sh /run.sh
RUN chmod a+x /run.sh

CMD [ "/run.sh" ]
