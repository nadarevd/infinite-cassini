# Meadow Docs 🌱

Engineering documentation website for the **Meadow** iOS app (`../Meadow`) —
architecture, state management, design patterns, Apple Music integration, and
how to run the app on a real iPhone.

Built with **Vue 3 + Vite + Tailwind CSS v4**.

## Run it

```sh
npm install
npm run dev      # local dev server with hot reload
```

## Build for production

```sh
npm run build    # outputs static site to dist/
npm run preview  # serve the production build locally
```

## Structure

```
src/
├── App.vue              shell: sidebar / top nav, scrollspy, footer
├── nav.js               single source of truth for section ids + labels
├── style.css            Tailwind v4 setup, theme tokens, doc typography
├── components/          SideNav, TopNav, ThemeToggle, DocSection,
│                        Callout, Pill, GrowthPath, ArchDiagram
└── sections/            one Vue component per documentation section
```

Light/dark theme follows the system by default; the toggle persists a manual
override in `localStorage`.
