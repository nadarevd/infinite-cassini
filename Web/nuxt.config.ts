import tailwindcss from '@tailwindcss/vite'

// https://nuxt.com/docs/api/configuration/nuxt-config
//
// Deliberately minimal. This is scaffolding: the folder structure and the
// deployment target are decided, everything else is open.

export default defineNuxtConfig({
  compatibilityDate: '2026-09-10',

  // Vercel Web Analytics. The module registers the client plugin and the
  // route tracking itself; there is nothing to add to a layout.
  //
  // It only reports from a Vercel deployment. The script it injects posts to
  // `/_vercel/insights/*`, which Vercel's edge adds to the deployment, so on
  // any other host the requests 404 and the dashboard stays empty. See the
  // deploy note at the bottom of this file.
  //
  // `package.json` carries an `overrides` entry pinning this package's
  // optional `vue-router` peer to ours: it still declares `^4`, and Nuxt 4.5
  // ships vue-router 5, so npm refuses the install without it. Scoped to this
  // one peer rather than `--legacy-peer-deps`, which would switch peer
  // resolution off for every package in the tree.
  modules: ['@pinia/nuxt', '@vercel/analytics'],

  css: ['~/assets/css/tailwind.css'],

  runtimeConfig: {
    // Server-only. Nuxt reads these from NUXT_MAILCHIMP_API_KEY and
    // NUXT_MAILCHIMP_AUDIENCE_ID at runtime, and never sends them to the
    // browser: anything outside `public` stays on the server. The API key is
    // full-access, so that distinction is the whole reason the signup goes
    // through a server route instead of posting from the footer component.
    mailchimpApiKey: '',
    mailchimpAudienceId: '',

    public: {
      // MapTiler powers the demo map. Without a key the demo falls back to a
      // keyless raster basemap, so this is an upgrade rather than a hard
      // requirement — see Web/docs/demo.md.
      maptilerKey: '',
    },
  },

  // The demo's components are named in full (DemoMapSeedMarker.vue), so Nuxt
  // must not prefix them with their folder as well.
  components: [
    { path: '~/components/demo', pathPrefix: false },
    { path: '~/components/product', pathPrefix: false },
    { path: '~/components/home', pathPrefix: false },
    '~/components',
  ],

  vite: {
    plugins: [tailwindcss()],
  },

  devtools: { enabled: true },

  // No nitro preset set on purpose: Vercel detects Nuxt and picks its own.
  // Pin one only if a deploy actually needs it, since a wrong preset fails at
  // deploy time rather than at build time.
  //
  // The host matters to more than the build. Web Analytics reports through
  // `/_vercel/insights/*`, which exists because Vercel's edge adds it to the
  // deployment, so moving off Vercel silently stops the reporting rather than
  // breaking anything visible. Verified live: plantasong.com answers from
  // Vercel and that route returns 200.

  app: {
    head: {
      htmlAttrs: { lang: 'en' },
      meta: [
        { name: 'viewport', content: 'width=device-width, initial-scale=1' },
        // The domain is plantasong.com and the product is Meadow, so the
        // product name is stated wherever a scraper or a search result might
        // otherwise only see the domain. Per-page og:*/twitter:* tags come
        // from useMeadowSeo(); these are the constants under them.
        { name: 'application-name', content: 'Meadow' },
        { name: 'apple-mobile-web-app-title', content: 'Meadow' },
        { name: 'author', content: 'Meadow' },
        // The app is iOS-only, so Smart App Banner is worth having once the
        // App Store id exists. Replace the placeholder before shipping.
        // { name: 'apple-itunes-app', content: 'app-id=REPLACE_ME' },
      ],
      link: [
        // The SVG is the one modern browsers use; the 32px PNG covers Safari
        // and anything older. Both are the green tile, so the mark reads on a
        // light and a dark tab bar without a second, inverted file.
        { rel: 'icon', type: 'image/svg+xml', href: '/favicon.svg' },
        { rel: 'icon', type: 'image/png', sizes: '32x32', href: '/favicon-32.png' },
        { rel: 'apple-touch-icon', sizes: '180x180', href: '/apple-touch-icon.png' },
      ],
    },
  },

  typescript: {
    strict: true,
  },
})
