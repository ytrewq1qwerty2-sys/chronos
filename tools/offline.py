"""Populate Godot's scoped PWA cache for a classroom visit, including the first load."""
from pathlib import Path
import json,re
web=Path(__file__).resolve().parents[1]/"output/web"
file=web/"index.service.worker.js"
source=file.read_text()
files=[p.name for p in web.glob('index.*') if p!=file]
assert {'index.pck','index.wasm','index.html'}.issubset(files)
source,count=re.subn(r'const CACHED_FILES = .*?;', 'const CACHED_FILES = '+json.dumps(sorted(files))+';',source)
assert count==1
source=re.sub(r'const CACHEABLE_FILES = .*?;', 'const CACHEABLE_FILES = [];',source)
source=source.replace('cache.match(event.request)',"cache.match(isNavigate ? 'index.html' : event.request)")
assert "isNavigate ? 'index.html'" in source
source=re.sub(r"return \('navigationPreload'.*?;", "return self.clients.claim();",source)
assert "return self.clients.claim();" in source
file.write_text(source)
