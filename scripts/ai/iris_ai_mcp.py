"""The tools of the user's other servers: MCP over HTTP ("mcp"), or an OpenAPI tool server such as mcpo ("openapi").

A server's tools are listed when the settings page tests it, and kept with its address: a question asks nothing before
a tool is really used. Nothing here starts a program: an MCP that is a local command goes through a bridge (mcpo).
"""
import json
import re
import urllib.error
import urllib.parse
import urllib.request

from iris_ai_http import ServerError, call, clean_key, opener, text_of

MOST_TOOLS = 40


def _schema(value, root=None, depth=0):
    """A tool's arguments as a plain JSON schema: references are put in place, a loop ends as any object."""
    if isinstance(value, list):
        return [_schema(v, root, depth) for v in value]
    if not isinstance(value, dict):
        return value
    if "$ref" in value:
        target = root
        for part in str(value["$ref"]).lstrip("#/").split("/"):
            target = target.get(part) if isinstance(target, dict) else None
        return _schema(target, root, depth + 1) if isinstance(target, dict) and depth < 6 else {"type": "object"}
    return {k: _schema(v, root, depth) for k, v in value.items() if k not in ("$schema", "$defs", "definitions")}


def _tool(name, description, parameters, reads=False):
    parameters = parameters if isinstance(parameters, dict) else {}
    return {"name": str(name), "description": " ".join(str(description or "").split())[:500],
            "parameters": {**parameters, "type": "object", "properties": parameters.get("properties") or {}}, "reads": reads}


class Mcp:
    """One short MCP session over streamable HTTP."""
    def __init__(self, url, key):
        self.url, self.key, self.session, self.version, self._id = url, key, "", "", 0
        hello = self.ask("initialize", {"protocolVersion": "2025-06-18", "capabilities": {},
                                        "clientInfo": {"name": "inir-ai-copilot", "version": "1"}}, timeout=10)
        if "protocolVersion" not in hello:
            raise ServerError("not an MCP server")
        self.version = str(hello["protocolVersion"])
        self._post({"jsonrpc": "2.0", "method": "notifications/initialized"}, 10)

    def _post(self, body, timeout):
        headers = {"Accept": "application/json, text/event-stream", "Content-Type": "application/json"}
        if self.key:
            headers["Authorization"] = f"Bearer {self.key}"
        if self.session:
            headers["Mcp-Session-Id"] = self.session
        if self.version:
            headers["MCP-Protocol-Version"] = self.version
        try:
            with opener.open(urllib.request.Request(self.url, data=json.dumps(body).encode(), headers=headers), timeout=timeout) as resp:
                self.session = resp.headers.get("Mcp-Session-Id") or self.session
                if "id" not in body:
                    return None
                if "event-stream" not in (resp.headers.get("Content-Type") or ""):
                    return json.loads(resp.read(8_000_000))
                # Other messages may come first: the answer is the one with our id.
                data, size = [], 0
                for raw in resp:
                    size += len(raw)
                    if size > 8_000_000:
                        raise ServerError("answer too long")
                    line = raw.decode("utf-8").rstrip("\r\n")
                    if line.startswith("data:"):
                        data.append(line[5:].strip())
                    elif not line and data:
                        message, data = json.loads("\n".join(data)), []
                        if isinstance(message, dict) and message.get("id") == body["id"] and "method" not in message:
                            return message
                return json.loads("\n".join(data)) if data else None
        except urllib.error.HTTPError as e:
            raise ServerError(f"HTTP {e.code}") from None
        except ServerError:
            raise
        except Exception as e:
            raise ServerError(str(getattr(e, "reason", e))) from None

    def ask(self, method, params, timeout=20):
        self._id += 1
        answer = self._post({"jsonrpc": "2.0", "id": self._id, "method": method, "params": params}, timeout)
        if not isinstance(answer, dict) or answer.get("jsonrpc") != "2.0":
            raise ServerError("not an MCP server")
        if answer.get("error"):
            error = answer["error"]
            raise ServerError(str(error.get("message") if isinstance(error, dict) else error)[:300])
        return answer.get("result") if isinstance(answer.get("result"), dict) else {}


def list_tools(url, key):
    """The kind of the server at this address and its tools."""
    key = clean_key(key)
    try:
        mcp, found, cursor = Mcp(url, key), [], None
        for _ in range(10):
            page = mcp.ask("tools/list", {"cursor": cursor} if cursor else {})
            found += [t for t in page.get("tools") or [] if isinstance(t, dict) and t.get("name")]
            cursor = page.get("nextCursor")
            if not cursor:
                break
        return "mcp", [_tool(t["name"], t.get("description"), _schema(t.get("inputSchema"), t.get("inputSchema")),
                             (t.get("annotations") or {}).get("readOnlyHint") is True) for t in found][:MOST_TOOLS]
    except ServerError as e:
        if str(e) in ("HTTP 401", "HTTP 403"):
            raise
        failure = e
    try:
        spec = call(f"{url}/openapi.json", key)
        tools = []
        for path, ways in (spec.get("paths") or {}).items():
            post = ways.get("post") if isinstance(ways, dict) else None
            if not post or "{" in path:
                continue
            body = post.get("requestBody", {}).get("content", {}).get("application/json", {}).get("schema")
            tools.append(_tool(path.strip("/"), post.get("description") or post.get("summary"), _schema(body, spec)))
    except (ServerError, AttributeError):
        raise failure from None
    if not tools:
        raise failure
    return "openapi", tools[:MOST_TOOLS]


class OtherTools:
    """The tools of every server that is on, named after their server so that two never mix."""
    def __init__(self, servers):
        self.tools = {}
        for server in servers if isinstance(servers, list) else []:
            if not isinstance(server, dict) or server.get("kind") not in ("mcp", "openapi") or server.get("on") is False:
                continue
            prefix = re.sub(r"[^a-z0-9]+", "_", str(server.get("name") or "").lower()).strip("_")[:20] or "server"
            for tool in server.get("tools") or []:
                if len(self.tools) >= MOST_TOOLS:
                    return
                base = f"{prefix}__" + re.sub(r"[^a-zA-Z0-9_-]", "_", tool["name"])[:38]
                name, n = base, 2
                while name in self.tools:
                    name, n = f"{base}_{n}", n + 1
                self.tools[name] = (server, tool)

    def described(self):
        return [{"type": "function", "function": {"name": name, "description": f"[{server.get('name')}] {tool.get('description', '')}",
                                                  "parameters": tool["parameters"]}}
                for name, (server, tool) in self.tools.items()]

    def label(self, name, args):
        """What the user reads before allowing it: the whole call."""
        server, tool = self.tools[name]
        return f"{server.get('name')} > {tool['name']} {json.dumps(args, ensure_ascii=False)}"

    def reads(self, name):
        return self.tools[name][1].get("reads") is True

    def run(self, name, args):
        server, tool = self.tools[name]
        url, key = str(server["url"]).rstrip("/"), clean_key(server.get("key"))
        if server["kind"] == "openapi":
            return text_of(call(f"{url}/{urllib.parse.quote(tool['name'])}", key, args, timeout=120)) or "Done (no text)."
        result = Mcp(url, key).ask("tools/call", {"name": tool["name"], "arguments": args}, timeout=120)
        text = "\n\n".join(str(c["text"]) for c in result.get("content") or [] if isinstance(c, dict) and c.get("type") == "text")
        if not text and result.get("structuredContent"):
            text = json.dumps(result["structuredContent"], ensure_ascii=False)
        if result.get("isError"):
            raise ServerError(text or "the tool failed")
        return text or "Done (no text)."
