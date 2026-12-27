FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PYTEST_ADDOPTS="-p no:cacheprovider" \
    DATA_DIR=/data \
    PORT=5000

WORKDIR /app

# Dependencies first, so this layer is reused when only the code changes.
COPY requirements.txt .
RUN pip install -r requirements.txt

COPY portal/ portal/
COPY tests/ tests/
COPY run.py pytest.ini ./

# Run as a normal user. /data is created and owned here so that a new named
# volume mounted on it inherits the ownership and is writable.
RUN useradd --create-home --uid 10001 portal \
    && mkdir /data && chown portal:portal /data
USER portal

EXPOSE 5000
CMD ["python", "run.py"]
