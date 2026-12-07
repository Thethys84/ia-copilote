"""JSON over HTTP for the user's servers (search, skills, tools)."""
import json
import re
import urllib.error
import urllib.request


class ServerError(Exception):
    pass


class _NoRedirect(urllib.request.HTTPRedirectHandler):
    """A redirect would carry the key to another address."""
    def redirect_request(self, *args, **kwargs):
        return None


opener = urllib.request.build_opener(_NoRedirect)


def call(url, key="", body=None, timeout=10):
    headers = {"Accept": "application/json"}
    if key:
        headers["Authorization"] = f"Bearer {key}"
    data = None
    if body is not None:
        data = json.dumps(body).encode("utf-8")
        headers["Content-Type"] = "application/json"
    try:
        with opener.open(urllib.request.Request(url, data=data, headers=headers), timeout=timeout) as resp:
            return json.loads(resp.read(8_000_000).decode("utf-8"))
    except urllib.error.HTTPError as e:
        detail = ""
        try:
            detail = json.loads(e.read(4000).decode("utf-8"))["detail"]
            detail = detail["message"] if isinstance(detail, dict) else detail if isinstance(detail, str) else ""
        except Exception:
            pass
        raise ServerError(detail if detail and e.code not in (401, 403, 404, 405) else f"HTTP {e.code}") from None
    except Exception as e:
        raise ServerError(str(getattr(e, "reason", e))) from None


def text_of(data):
    """A tool answers with a text or a list of texts."""
    if isinstance(data, list):
        return "\n\n".join(text_of(d) for d in data if d)
    if isinstance(data, dict):
        return str(data.get("text") or json.dumps(data, ensure_ascii=False))
    return str(data or "")


def clean_key(key):
    return re.sub(r"[\r\n]", "", str(key or ""))
