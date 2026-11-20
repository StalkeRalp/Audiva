"""Copy only the public Supabase client settings from the web .env."""

import json
from pathlib import Path

mobile_root = Path(__file__).resolve().parents[1]
source = mobile_root.parent / ".env"
values: dict[str, str] = {}

for raw_line in source.read_text(encoding="utf-8").splitlines():
    line = raw_line.strip()
    if not line or line.startswith("#") or "=" not in line:
        continue
    name, value = line.split("=", 1)
    values[name.strip()] = value.strip().strip("\"'")

url = values.get("NEXT_PUBLIC_SUPABASE_URL", "")
public_key = values.get("NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY") or values.get(
    "NEXT_PUBLIC_SUPABASE_ANON_KEY", ""
)
if not url or not public_key:
    raise SystemExit("NEXT_PUBLIC_SUPABASE_URL et une clé publique Supabase sont requises dans ../.env")

destination = mobile_root / "assets" / "config" / "supabase.json"
destination.parent.mkdir(parents=True, exist_ok=True)
destination.write_text(
    json.dumps(
        {"SUPABASE_URL": url, "SUPABASE_ANON_KEY": public_key},
        indent=2,
    )
    + "\n",
    encoding="utf-8",
)
destination.chmod(0o600)
print(f"Configuration mobile mise à jour : {destination.relative_to(mobile_root)}")
