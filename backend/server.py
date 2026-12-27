import json, os, secrets
import httpx
from fastapi import FastAPI, Header, HTTPException
from fastapi.responses import StreamingResponse

KEY = os.environ["GEMINI_API_KEY"]
TOKEN = os.environ["ORACLE_TOKEN"]
MODEL = os.getenv("GEMINI_MODEL", "gemini-3.8-flash")
app = FastAPI()

@app.post("/chat")
async def chat(body: dict, x_token: str = Header("")):
    if not secrets.compare_digest(x_token.encode(), TOKEN.encode()):
        raise HTTPException(401, "Wrong access token")
    payload = {
        "systemInstruction": {"parts": [{"text": "You are ORACLE AI. Reply briefly in the user's language (Hindi or English). Never claim to have done a device action."}]},
        "contents": [{"role": m["role"], "parts": [{"text": m["text"]}]} for m in body["messages"] if m["text"]],
    }
    client = httpx.AsyncClient(timeout=60)
    req = client.build_request("POST", f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:streamGenerateContent?alt=sse", headers={"x-goog-api-key": KEY}, json=payload)
    res = await client.send(req, stream=True)
    if res.status_code != 200:
        detail = (await res.aread()).decode()[:300]
        await client.aclose()
        raise HTTPException(502, detail)

    async def stream():
        try:
            async for line in res.aiter_lines():
                if line.startswith("data: "):
                    for c in json.loads(line[6:]).get("candidates", [])[:1]:
                        for part in c.get("content", {}).get("parts", []):
                            if not part.get("thought"):
                                yield part.get("text", "")
        finally:
            await client.aclose()

    return StreamingResponse(stream(), media_type="text/plain; charset=utf-8")
