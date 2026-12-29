# JARVIS ENTERTAINMENT Backend

Initial FastAPI service.

## Run locally

1. Create and activate a Python virtual environment.
2. Install dependencies:

```bash
pip install -r requirements.txt
```

3. Start the development server from the `backend` directory:

```bash
uvicorn app.main:app --reload
```

4. Check the health endpoint at `/api/v1/health`.
5. Interactive API documentation is available at `/docs`.

This is a development scaffold. Authentication, database integration, production CORS origins, and deployment configuration will be added in later steps.
