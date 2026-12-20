FROM postgres:18-bookworm
RUN apt-get update && apt-get install -y --no-install-recommends python3 \
    && apt-get clean
WORKDIR /demo
COPY schema.sql seed.sql verify.py ./
COPY scripts/ scripts/
COPY tests/ tests/
USER postgres
ENTRYPOINT ["python3", "-B", "verify.py"]
CMD []
