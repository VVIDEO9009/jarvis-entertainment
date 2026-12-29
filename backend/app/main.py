from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

app = FastAPI(
    title="JARVIS ENTERTAINMENT API",
    description="API for the JARVIS ENTERTAINMENT artist and casting marketplace.",
    version="0.1.0",
)

# Development-friendly CORS. Restrict allowed origins before production deployment.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["*"],
)


@app.get("/")
async def root():
    return {
        "app": "JARVIS ENTERTAINMENT",
        "status": "running",
        "version": "0.1.0",
    }


@app.get("/api/v1/health")
async def health():
    return {
        "status": "ok",
        "service": "jarvis-entertainment-api",
    }
