FROM ghcr.io/df-wu/catalina-voice-lab-models@sha256:cbc19c529d0805562713cc2b2f6d1df6dcdfa8d7ecd7fe6fdcfa595db6b639db

COPY --chmod=755 seed-runtime.sh /usr/local/bin/seed-runtime.sh

ENTRYPOINT ["/usr/local/bin/seed-runtime.sh"]
