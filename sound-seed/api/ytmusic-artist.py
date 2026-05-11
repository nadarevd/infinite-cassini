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


def _map_release(item):
    if not isinstance(item, dict):
        return None

    title = item.get("title")
    if not title:
        return None

    browse_id = item.get("browseId") or item.get("playlistId")
    year = item.get("year")

    return {
        "title": title,
        "year": str(year) if year is not None else None,
        "type": item.get("type") or None,
        "artworkUrl": _pick_artwork_url(item.get("thumbnails")),
        "browseId": browse_id,
    }


def _map_song_to_release(item):
    if not isinstance(item, dict):
        return None

    title = item.get("title")
    if not title:
        return None

    album = item.get("album") or {}
    album_title = album.get("name") if isinstance(album, dict) else None
    album_id = album.get("id") if isinstance(album, dict) else None

    display_title = album_title or title

    return {
        "title": display_title,
        "year": None,
        "type": "Single",
        "artworkUrl": _pick_artwork_url(item.get("thumbnails")),
        "browseId": album_id or item.get("videoId"),
    }


def _map_section(section_value):
    if isinstance(section_value, dict):
        raw_items = section_value.get("results") or []
    elif isinstance(section_value, list):
        raw_items = section_value
    else:
        raw_items = []

    mapped = []
    for item in raw_items:
        release = _map_release(item)
        if release:
            mapped.append(release)
    return mapped


def _dedupe_releases(releases):
    seen = set()
    deduped = []

    for release in releases:
        key = (release.get("title") or "").strip().lower()
        if not key or key in seen:
            continue
        seen.add(key)
        deduped.append(release)

    return deduped


def _search_albums_fallback(ytmusic, artist_name):
    fallback_results = ytmusic.search(artist_name, filter="albums", limit=24)
    mapped = []

    for item in fallback_results:
        release = _map_release(item)
        if release:
            mapped.append(release)

    return _dedupe_releases(mapped)[:16]


def _search_singles_fallback(ytmusic, artist_name):
    fallback_results = ytmusic.search(artist_name, filter="songs", limit=32)
    mapped = []

    for item in fallback_results:
        release = _map_song_to_release(item)
        if release:
            mapped.append(release)

    return _dedupe_releases(mapped)[:16]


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
        artist_query = parse_qs(parsed_url.query).get("q", [""])[0].strip()

        if not artist_query:
            self._send_json(200, {"artist": None})
            return

        try:
            ytmusic = YTMusic(_load_auth_headers())
            artist_results = ytmusic.search(artist_query, filter="artists", limit=1)

            if not artist_results:
                self._send_json(200, {"artist": None})
                return

            artist_hit = artist_results[0]
            browse_id = artist_hit.get("browseId")

            if not browse_id:
                self._send_json(200, {"artist": None})
                return

            artist_payload = ytmusic.get_artist(browse_id)

            albums = _map_section(artist_payload.get("albums"))
            singles = _map_section(artist_payload.get("singles"))
            featured = _map_section(artist_payload.get("featured_on"))

            # Some artists return sparse sections unless we expand manually.
            albums_section = artist_payload.get("albums") or {}
            albums_params = albums_section.get("params") if isinstance(albums_section, dict) else None
            if albums_params:
                try:
                    expanded_albums = ytmusic.get_artist_albums(browse_id, albums_params)
                    expanded_mapped = _map_section(expanded_albums)
                    if expanded_mapped:
                        albums = expanded_mapped
                except Exception:
                    pass

            if not albums:
                albums = _search_albums_fallback(ytmusic, artist_query)

            if not singles:
                singles = _search_singles_fallback(ytmusic, artist_query)

            albums = _dedupe_releases(albums)
            singles = _dedupe_releases(singles)
            featured = _dedupe_releases(featured)

            fallback_banner = None
            if albums:
                fallback_banner = albums[0].get("artworkUrl")
            elif singles:
                fallback_banner = singles[0].get("artworkUrl")

            response_payload = {
                "artist": {
                    "name": artist_payload.get("name") or artist_hit.get("artist") or artist_query,
                    "description": artist_payload.get("description") or None,
                    "subscribers": artist_payload.get("subscribers") or None,
                    "imageUrl": _pick_artwork_url(artist_payload.get("thumbnails")),
                    "bannerUrl": fallback_banner,
                    "albums": albums,
                    "singles": singles,
                    "featuredOn": featured,
                }
            }

            self._send_json(200, response_payload)
        except Exception as exc:
            self._send_json(500, {"error": str(exc)})