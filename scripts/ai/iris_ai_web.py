"""The user's own web search server, and the skills of an Open WebUI backend.

The server is either pi-web-access behind its HTTP tools (POST /web_search, /fetch_content, /get_search_content: the
"tools" kind, which also reads pages) or a SearXNG with its JSON format on ("searxng"). Nothing here runs a command.

Run directly, it answers the settings page: {"servers": [...], "backend": {...}, "skill": {...}} on standard input, the
state as JSON out.
"""
import json
import re
import socket
import sys
import unicodedata
import urllib.parse
from concurrent.futures import ThreadPoolExecutor

from iris_ai_http import ServerError, call as _call, clean_key, text_of as _text
from iris_ai_mcp import list_tools


class WebServer:
    def __init__(self, config):
        config = config if isinstance(config, dict) else {}
        self.url = str(config.get("url") or "").strip().rstrip("/")
        self.key = clean_key(config.get("key"))
        self.kind = config.get("kind") if config.get("kind") in ("tools", "searxng") else ""
        self._pages = {}

    @property
    def ready(self):
        return bool(self.kind) and self.url.startswith(("http://", "https://"))

    @property
    def reads_pages(self):
        return self.ready and self.kind == "tools"

    def probe(self):
        """Which kind of server answers at this address, after a real search."""
        if not self.url.startswith(("http://", "https://")):
            raise ServerError("http:// ?")
        failure = None
        for kind in ("tools", "searxng"):
            self.kind = kind
            try:
                if self.search("Linux"):
                    return kind
                failure = failure or ServerError("no result")
            except ServerError as e:
                if str(e) in ("HTTP 401", "HTTP 403"):
                    self.kind = ""
                    raise
                # The first refusal tells the most, unless the address simply has no such tool.
                if failure is None or str(failure) in ("HTTP 404", "HTTP 405"):
                    failure = e
        self.kind = ""
        raise failure

    def _reachable(self):
        """A machine that is off is known in four seconds, not at the end of a search's own delay."""
        at = urllib.parse.urlsplit(self.url)
        try:
            socket.create_connection((at.hostname, at.port or (443 if at.scheme == "https" else 80)), timeout=4).close()
        except (OSError, ValueError) as e:
            raise ServerError(str(e)) from None

    def search(self, query):
        self._reachable()
        if self.kind == "tools":
            text = _text(_call(f"{self.url}/web_search", self.key, {"query": query, "numResults": 8}, timeout=30))
            # The end speaks of a tool the model does not have.
            return re.split(r"\n---\nFull search results are stored", text)[0].strip()
        data = _call(f"{self.url}/search?" + urllib.parse.urlencode({"q": query, "format": "json"}), self.key, timeout=15)
        hits = data.get("results") if isinstance(data, dict) else None
        return "\n\n".join(f"### {h.get('title', '')}\nURL: {h.get('url', '')}\n{(h.get('content') or '')[:500]}"
                           for h in (hits or [])[:8] if isinstance(h, dict))

    def read(self, url, find="", most=12000):
        if not url.startswith(("http://", "https://")):
            raise ServerError("only http(s) addresses can be read")
        if url not in self._pages:
            self._pages[url] = _text(_call(f"{self.url}/fetch_content", self.key, {"url": url}, timeout=90))
        text = self._pages[url]
        rest = re.search(r'\n---\nShowing [\s\S]*?responseId: "([^"]+)"[\s\S]*$', text)
        body = text[:rest.start()] if rest else text
        body = re.sub(r"!\[[^\]]*\]\([^)]*\)", "", body)       # pictures: only long addresses
        if find:
            passages = find_passages(body, find, most)
            if not passages and rest:
                passages = _text(_call(f"{self.url}/get_search_content", self.key,
                                       {"responseId": rest.group(1), "findText": find}, timeout=30))[:most]
            return passages or f"'{find}' is not in this page."
        if len(body) <= most:
            return body + ("\n[... the page goes on: call read_page again with 'find' to look further]" if rest else "")
        return body[:most] + "\n[... the page goes on: call read_page again with 'find' to look further]"


def find_passages(text, words, most):
    """The parts of `text` around each place where `words` stand, without overlap."""
    out, size, end = [], 0, 0
    for m in re.finditer(re.escape(words), text, re.IGNORECASE):
        if m.start() < end:
            continue
        start, end = max(end, m.start() - 500), min(len(text), m.end() + 1000)
        out.append(text[start:end])
        size += end - start
        if size >= most:
            break
    return "\n[...]\n".join(out)[:most]


class Skills:
    """The skills the key's account can see on an Open WebUI server; their texts are fetched only when used."""
    def __init__(self, url, key):
        self.url = f"{str(url).rstrip('/')}/api/v1"
        self.key = key
        self.items = []

    def load(self, timeout=4, off=()):
        data = _call(f"{self.url}/skills/", self.key, timeout=timeout)
        self.items = [{"id": str(s["id"]), "name": str(s.get("name") or s["id"]),
                       "description": " ".join(str(s.get("description") or "").split())[:300]}
                      for s in (data if isinstance(data, list) else [])
                      if isinstance(s, dict) and s.get("id") and s.get("is_active", True) and s["id"] not in off]
        return self.items

    def create(self, name, description, content):
        """Adds a skill to the server, seen by this account only."""
        plain = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode().lower()
        skill_id = re.sub(r"[^a-z0-9]+", "-", plain).strip("-")[:60]
        if not skill_id or not content.strip():
            raise ServerError("a name and instructions are needed")
        head = f"---\nname: {skill_id}\ndescription: {json.dumps(description, ensure_ascii=False)}\n---\n\n"
        _call(f"{self.url}/skills/create", self.key, {"id": skill_id, "name": name, "description": description,
                                                      "content": content if content.startswith("---\n") else head + content, "access_grants": []})

    def find(self, name):
        name = str(name or "").strip().lstrip("/").lower()
        return next((s for s in self.items if name in (s["id"].lower(), s["name"].lower())), None)

    def called(self, question):
        """The skill a question calls by starting with /its-id."""
        m = re.match(r"\s*/([^\s/]+)(?=\s|$)", str(question or ""))
        return self.find(m.group(1)) if m else None

    def read(self, skill):
        """Its text, and whether the user wrote it: on a shared server, another person's skill is not the user's word."""
        data = _call(f"{self.url}/skills/id/{urllib.parse.quote(skill['id'], safe='')}", self.key)
        text = re.sub(r"\A---\n[\s\S]*?\n---\n", "", str((data or {}).get("content") or "")).strip()
        own = False
        try:
            mine = _call(f"{self.url}/skills/list?" + urllib.parse.urlencode({"view_option": "created", "query": skill["name"]}), self.key, timeout=5)
            own = any(s.get("id") == skill["id"] for s in mine["items"])
        except (ServerError, AttributeError, KeyError, TypeError):
            pass
        return text[:24000], own


def probe(server):
    """What one server offers: web search (with or without page reading), or tools."""
    url = str(server.get("url") or "").strip().rstrip("/")
    state = {"id": server.get("id"), "kind": "", "tools": [], "error": ""}
    try:
        try:
            state["kind"] = WebServer({"url": url, "key": server.get("key")}).probe()
        except ServerError as e:
            if str(e) in ("HTTP 401", "HTTP 403") or not url.startswith(("http://", "https://")):
                raise
            state["kind"], state["tools"] = list_tools(url, server.get("key"))
    except ServerError as e:
        state["error"] = str(e)[:200]
    return state


def main():
    asked = json.loads(sys.stdin.read())
    state = {"servers": [], "skills": None, "skillError": ""}
    backend = asked.get("backend")
    if backend:
        skills = Skills(backend.get("url"), backend.get("key"))
        new = asked.get("skill")
        if new:
            try:
                skills.create(str(new.get("name") or "").strip(), str(new.get("description") or "").strip(), str(new.get("content") or ""))
            except ServerError as e:
                state["skillError"] = str(e)[:200]
        try:
            state["skills"] = {"items": skills.load(timeout=8), "error": ""}
        except ServerError as e:
            state["skills"] = {"items": [], "error": str(e)[:200]}
    with ThreadPoolExecutor(8) as pool:
        state["servers"] = list(pool.map(probe, asked.get("servers") or []))
    print(json.dumps(state))


if __name__ == "__main__":
    main()
