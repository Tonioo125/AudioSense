# AudioSense Phase 7: one-image local API + web interface.
# The notebook is the single source of code: in app mode the final notebook cell starts FastAPI/uvicorn.
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    AUDIOSENSE_APP=1 \
    AUDIOSENSE_HOST=0.0.0.0 \
    AUDIOSENSE_PORT=8000 \
    HF_HOME=/root/.cache/huggingface \
    TORCH_HOME=/root/.cache/torch

WORKDIR /srv/audiosense

# Install the pinned notebook/API dependencies first, then the heavier speech stack (CPU wheels).
COPY requirements.txt requirements-speech.txt ./
RUN pip install --upgrade pip \
    && pip install -r requirements.txt -r requirements-speech.txt

COPY . .

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=10s --start-period=600s --retries=5 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=5)"

# nbconvert executes the notebook; the app-mode cell starts the blocking uvicorn server in the kernel.
CMD ["python", "-m", "jupyter", "nbconvert", "--to", "notebook", "--execute", "--output-dir", "/tmp", "--output", "app_runtime", "AudioSense.ipynb"]
