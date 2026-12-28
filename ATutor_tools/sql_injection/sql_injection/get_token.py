import httpx
import re

res = httpx.get("http://127.0.0.1:8009/login.php")

# Cách 1: regex chính xác
match = re.search(
    r'hex_sha1\(document\.form\.form_password\.value\)\s*\+\s*"([a-f0-9]{40})"',
    res.text
)
token = match.group(1) if match else None

print(f"[*] Token: {token}")