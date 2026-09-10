import json
import os
from http.server import BaseHTTPRequestHandler
from urllib.parse import parse_qs, urlparse

from ytmusicapi import YTMusic


def _load_auth_headers():
    raw = os.getenv("YTMUSIC_BROWSER_AUTH_JSON")
    if raw:
        return json.loads(raw)

    root = os.path.dirname(os.path.dirname(__file__))
    browser_json_path = os.path.join(root, "browser.json")

    if not os.path.exists(browser_json_path):
        raise RuntimeError(
            "Missing browser.json. Run ytmusicapi browser locally or set YTMUSIC_BROWSER_AUTH_JSON in environment variables."
        )

    with open(browser_json_path, "r", encoding="utf-8") as auth_file:
        return json.load(auth_file)


def _pick_artwork_url(thumbnails):
    if not isinstance(thumbnails, list) or not thumbnails:
        return None

    for thumb in reversed(thumbnails):
        url = thumb.get("url") if isinstance(thumb, dict) else None
        if url:
            return url

    return None


def _to_music_track(item):
    provider_track_id = item.get("videoId")
    title = item.get("title")
    if not provider_track_id or not title:
        return None

    artists = item.get("artists") or []
    artist_name = "Unknown artist"
    artist_id = None
    if artists and isinstance(artists[0], dict):
        artist_name = artists[0].get("name") or artist_name
        artist_id = artists[0].get("id") or artists[0].get("browseId")

    album = item.get("album") or {}
    album_name = album.get("name") if isinstance(album, dict) else None
    album_id = album.get("id") if isinstance(album, dict) else None

    return {
        "provider": "youtube",
        "providerTrackId": provider_track_id,
        "title": title,
        "artists": [{"name": artist_name, "providerArtistId": artist_id}],
        "album": {
            "title": album_name,
            "artworkUrl": _pick_artwork_url(item.get("thumbnails")),
            "providerAlbumId": album_id,
        },
        "previewUrl": None,
        "externalUrl": f"https://music.youtube.com/watch?v={provider_track_id}",
        "isPlayable": True,
    }


class handler(BaseHTTPRequestHandler):
    def _send_json(self, status_code, payload):
        body = json.dumps(payload).encode("utf-8")
        self.send_response(status_code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        parsed_url = urlparse(self.path)
        query = parse_qs(parsed_url.query).get("q", [""])[0].strip()

        if not query:
            self._send_json(200, {"tracks": []})
            return

        try:
            ytmusic = YTMusic(_load_auth_headers())
            results = ytmusic.search(query, filter="songs", limit=10)
            tracks = []

            for item in results:
                mapped_track = _to_music_track(item)
                if mapped_track:
                    tracks.append(mapped_track)

            self._send_json(200, {"tracks": tracks})
        except Exception as exc:
            self._send_json(500, {"error": str(exc)})