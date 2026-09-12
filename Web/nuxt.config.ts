import tailwindcss from '@tailwindcss/vite'

// https://nuxt.com/docs/api/configuration/nuxt-config
//
// Deliberately minimal. This is scaffolding: the folder structure and the
// deployment target are decided, everything else is open.

export default defineNuxtConfig({
  compatibilityDate: '2026-09-10',

  css: ['~/assets/css/tailwind.css'],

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
