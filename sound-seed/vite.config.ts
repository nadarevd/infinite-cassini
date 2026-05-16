/// <reference types="vitest" />

import legacy from '@vitejs/plugin-legacy'
import vue from '@vitejs/plugin-vue'
import { execFile } from 'child_process'
import fs from 'fs'
import path from 'path'
import { defineConfig } from 'vite'
import { promisify } from 'util'

const execFileAsync = promisify(execFile)

const sendJson = (res: any, statusCode: number, payload: unknown) => {
  const body = JSON.stringify(payload)
  res.statusCode = statusCode
  res.setHeader('Content-Type', 'application/json')
  res.end(body)
}

const ytmusicSearchScript = `
import json
import sys
from ytmusicapi import YTMusic

query = sys.argv[1]
ytmusic = YTMusic('browser.json')
results = ytmusic.search(query, filter='songs', limit=10)
tracks = []

for item in results:
    video_id = item.get('videoId')
    title = item.get('title')
    if not video_id or not title:
        continue

    artists = item.get('artists') or []
    artist_name = 'Unknown artist'
    if artists and isinstance(artists[0], dict):
        artist_name = artists[0].get('name') or artist_name

    album = item.get('album') if isinstance(item.get('album'), dict) else {}
    album_name = album.get('name')

    thumbnails = item.get('thumbnails') if isinstance(item.get('thumbnails'), list) else []
    artwork_url = None
    for thumb in reversed(thumbnails):
        if isinstance(thumb, dict) and thumb.get('url'):
            artwork_url = thumb.get('url')
            break

    tracks.append({
        'provider': 'youtube',
        'providerTrackId': video_id,
        'title': title,
        'artists': [{'name': artist_name}],
        'album': {
            'title': album_name,
            'artworkUrl': artwork_url,
            'providerAlbumId': None,
        },
        'previewUrl': None,
        'externalUrl': f'https://music.youtube.com/watch?v={video_id}',
        'isPlayable': True,
    })

print(json.dumps({'tracks': tracks}))
`

const ytmusicArtistScript = `
import json
import sys
from ytmusicapi import YTMusic

query = sys.argv[1]
ytmusic = YTMusic('browser.json')

artist_results = ytmusic.search(query, filter='artists', limit=1)
if not artist_results:
  print(json.dumps({'artist': None}))
  raise SystemExit

artist_hit = artist_results[0]
browse_id = artist_hit.get('browseId')
if not browse_id:
  print(json.dumps({'artist': None}))
  raise SystemExit

artist_payload = ytmusic.get_artist(browse_id)

def pick_artwork_url(thumbnails):
  if not isinstance(thumbnails, list) or not thumbnails:
    return None
  for thumb in reversed(thumbnails):
    if isinstance(thumb, dict) and thumb.get('url'):
      return thumb.get('url')
  return None

def map_release(item):
  if not isinstance(item, dict):
    return None
  title = item.get('title')
  if not title:
    return None

  return {
    'title': title,
    'year': str(item.get('year')) if item.get('year') is not None else None,
    'type': item.get('type') or None,
    'artworkUrl': pick_artwork_url(item.get('thumbnails')),
    'browseId': item.get('browseId') or item.get('playlistId'),
  }

def map_section(section):
  if isinstance(section, dict):
    raw_items = section.get('results') or []
  elif isinstance(section, list):
    raw_items = section
  else:
    raw_items = []

  mapped = []
  for raw in raw_items:
    release = map_release(raw)
    if release:
      mapped.append(release)
  return mapped

albums = map_section(artist_payload.get('albums'))
singles = map_section(artist_payload.get('singles'))
featured = map_section(artist_payload.get('featured_on'))

fallback_banner = None
if albums:
  fallback_banner = albums[0].get('artworkUrl')
elif singles:
  fallback_banner = singles[0].get('artworkUrl')

print(json.dumps({
  'artist': {
    'name': artist_payload.get('name') or artist_hit.get('artist') or query,
    'description': artist_payload.get('description') or None,
    'subscribers': artist_payload.get('subscribers') or None,
    'imageUrl': pick_artwork_url(artist_payload.get('thumbnails')),
    'bannerUrl': fallback_banner,
    'albums': albums,
    'singles': singles,
    'featuredOn': featured,
  }
}))
`

const ytmusicDevApiPlugin = () => ({
  name: 'ytmusic-dev-api',
  configureServer(server: any) {
    server.middlewares.use('/api/ytmusic-search', async (req: any, res: any) => {
      if (req.method !== 'GET') {
        sendJson(res, 405, { error: 'Method not allowed' })
        return
      }

      const requestUrl = new URL(req.url || '/', 'http://localhost')
      const query = (requestUrl.searchParams.get('q') || '').trim()

      if (!query) {
        sendJson(res, 200, { tracks: [] })
        return
      }

      const browserJsonPath = path.join(process.cwd(), 'browser.json')
      if (!fs.existsSync(browserJsonPath)) {
        sendJson(res, 500, {
          // Missing browser.json. Run ~/Library/Python/3.9/bin/ytmusicapi browser in the project root.
          error: 'Uh oh! There\'s an issue with youtube music. Let the developers know! (Error code: 001)',
        })
        return
      }

      try {
        const { stdout } = await execFileAsync('python3', ['-c', ytmusicSearchScript, query], {
          cwd: process.cwd(),
          timeout: 30000,
          maxBuffer: 1024 * 1024 * 4,
        })

        const parsed = JSON.parse(stdout)
        sendJson(res, 200, parsed)
      } catch (error) {
        const message = error instanceof Error ? error.message : 'Failed to run ytmusicapi search.'
        sendJson(res, 500, { error: message })
      }
    })

    server.middlewares.use('/api/ytmusic-artist', async (req: any, res: any) => {
      if (req.method !== 'GET') {
        sendJson(res, 405, { error: 'Method not allowed' })
        return
      }

      const requestUrl = new URL(req.url || '/', 'http://localhost')
      const query = (requestUrl.searchParams.get('q') || '').trim()

      if (!query) {
        sendJson(res, 200, { artist: null })
        return
      }

      const browserJsonPath = path.join(process.cwd(), 'browser.json')
      if (!fs.existsSync(browserJsonPath)) {
        sendJson(res, 500, {
          // Missing browser.json. Run ~/Library/Python/3.9/bin/ytmusicapi browser in the project root.
          error: 'Uh oh! There\'s an issue with youtube music. Let the developers know! (Error code: 001)',
        })
        return
      }

      try {
        const { stdout } = await execFileAsync('python3', ['-c', ytmusicArtistScript, query], {
          cwd: process.cwd(),
          timeout: 30000,
          maxBuffer: 1024 * 1024 * 4,
        })

        const parsed = JSON.parse(stdout)
        sendJson(res, 200, parsed)
      } catch (error) {
        const message = error instanceof Error ? error.message : 'Failed to run ytmusicapi artist lookup.'
        sendJson(res, 500, { error: message })
      }
    })
  },
})

// https://vitejs.dev/config/
export default defineConfig({
  plugins: [
    ytmusicDevApiPlugin(),
    vue(),
    legacy({
      modernTargets: 'es2020',
      renderLegacyChunks: false,
      modernPolyfills: false
    })
  ],
  build: {
    target: 'es2020'
  },
  esbuild: {
    target: 'es2020'
  },
  optimizeDeps: {
    esbuildOptions: {
      target: 'es2020'
    }
  },
  resolve: {
    alias: {
      '@': path.resolve(__dirname, './src'),
    },
  },
  test: {
    globals: true,
    environment: 'jsdom'
  },
  server: {
    port: 3000
  }
})
