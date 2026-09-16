import tailwindcss from '@tailwindcss/vite'

// https://nuxt.com/docs/api/configuration/nuxt-config
//
// Deliberately minimal. This is scaffolding: the folder structure and the
// deployment target are decided, everything else is open.

export default defineNuxtConfig({
  compatibilityDate: '2026-09-10',

  modules: ['@pinia/nuxt'],

  css: ['~/assets/css/tailwind.css'],

  runtimeConfig: {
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

  // No nitro preset set on purpose. `nuxt generate` already produces the
  // static output Cloudflare Pages wants, and Pages detects Nuxt on its own.
  // Pin a preset only if the deploy actually needs one — I have not verified
  // the exact preset name against the installed Nitro, and a wrong one fails
  // at deploy time rather than at build time.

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
    },
  },

  typescript: {
    strict: true,
  },
})
