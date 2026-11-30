"""Authorize a separate Telegram session on this machine."""
import getpass
import os
import secrets
import tempfile
from pathlib import Path

from dotenv import dotenv_values, set_key
from telethon.sync import TelegramClient
from telethon.sessions import StringSession

config = Path(".env")
previous = dotenv_values(config)
print("Use the API ID and hash from https://my.telegram.org/apps.")
api_id = int(previous.get("TELEGRAM_API_ID") or input("API ID: "))
api_hash = previous.get("TELEGRAM_API_HASH") or getpass.getpass("API hash: ")
with TelegramClient(StringSession(), api_id, api_hash, device_model="Telegram MCP") as client:
    session = client.session.save()

# Publish the new credentials together, preserving chat filters and the local
# clients' bearer token if the user is renewing this host's Telegram session.
with tempfile.NamedTemporaryFile(dir=".", delete=False) as temp:
    temp_path = Path(temp.name)
try:
    if config.exists():
        temp_path.write_bytes(config.read_bytes())
    for key, value in {
        "TELEGRAM_API_ID": str(api_id),
        "TELEGRAM_API_HASH": api_hash,
        "TELEGRAM_SESSION_STRING": session,
        "TELEGRAM_MCP_HTTP_TOKEN": previous.get("TELEGRAM_MCP_HTTP_TOKEN") or secrets.token_urlsafe(32),
    }.items():
        set_key(temp_path, key, value)
    os.replace(temp_path, config)
finally:
    temp_path.unlink(missing_ok=True)
print("Telegram login saved.")
