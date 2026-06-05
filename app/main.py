import os
import time
import socket
from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse
import vertexai
from vertexai.generative_models import GenerativeModel

app = FastAPI(title="GKE AI Agent Demo")

POD_NAME = os.getenv("POD_NAME", "unknown")
PROJECT_ID = os.getenv("GCP_PROJECT_ID", "")
LOCATION = os.getenv("GCP_LOCATION", "asia-south1")
MODEL_NAME = os.getenv("MODEL_NAME", "gemini-2.0-flash")

model = None


@app.on_event("startup")
async def startup():
    global model
    vertexai.init(project=PROJECT_ID, location=LOCATION)
    model = GenerativeModel(MODEL_NAME)


@app.get("/health")
async def health():
    return {"status": "healthy", "pod": POD_NAME}


@app.get("/ready")
async def ready():
    if model is None:
        return JSONResponse(status_code=503, content={"status": "not ready"})
    return {"status": "ready", "pod": POD_NAME}


@app.post("/ask")
async def ask(request: Request):
    start = time.time()
    body = await request.json()
    prompt = body.get("prompt", "Say hello in one sentence.")

    response = model.generate_content(prompt)
    latency = round(time.time() - start, 3)

    return {
        "pod": POD_NAME,
        "model": MODEL_NAME,
        "prompt": prompt,
        "response": response.text,
        "latency_seconds": latency,
    }


@app.get("/stress")
async def stress():
    """CPU-intensive endpoint to trigger HPA scaling."""
    start = time.time()
    total = 0
    for i in range(5_000_000):
        total += i * i
    latency = round(time.time() - start, 3)
    return {"pod": POD_NAME, "computation": "done", "latency_seconds": latency}


@app.get("/")
async def root():
    return {
        "service": "GKE AI Agent Demo",
        "pod": POD_NAME,
        "hostname": socket.gethostname(),
        "endpoints": ["/ask", "/stress", "/health", "/ready"],
    }
