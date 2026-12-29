<script setup lang="ts">
/**
 * The frame both legal documents sit in.
 *
 * Two of these pages exist and they have to read identically — the same
 * typography, the same contents list, the same "last updated" line — so the
 * layout lives here and each page supplies only its prose.
 *
 * Sections are declared once, as data. The contents list and the headings are
 * both generated from that array, and each section's body arrives through a
 * named slot keyed on its id, so a heading can never drift from the link that
 * points at it.
 */
export interface LegalSection {
  id: string;
  title: string;
}

defineProps<{
  eyebrow: string;
  title: string;
  /** Shown under the title. One paragraph, plain language. */
  summary: string;
  /** Human-readable date, e.g. "15 September 2026". */
  updated: string;
  sections: LegalSection[];
}>();
</script>

<template>
  <main id="main" class="content-page legal">
    <header class="page-intro">
      <p class="eyebrow">{{ eyebrow }}</p>
      <h1>{{ title }}</h1>
      <p class="page-description">{{ summary }}</p>
      <p class="updated">Last updated {{ updated }}</p>
    </header>

    <div class="legal-body">
      <!-- Prerendered rather than built from the DOM on mount, so the contents
           list is in the static HTML for search engines and for anyone
           browsing without JavaScript. -->
      <nav class="toc" aria-labelledby="toc-title">
        <p id="toc-title" class="toc-title">Contents</p>
        <ol>
          <li v-for="(section, index) in sections" :key="section.id">
            <a :href="`#${section.id}`">
              <span class="toc-number">{{ index + 1 }}</span>
              {{ section.title }}
            </a>
          </li>
        </ol>
      </nav>

      <div class="prose">
        <section
          v-for="(section, index) in sections"
          :id="section.id"
          :key="section.id"
          :aria-labelledby="`${section.id}-title`"
        >
          <h2 :id="`${section.id}-title`">
            <span class="section-number">{{ index + 1 }}</span>
            {{ section.title }}
          </h2>
          <slot :name="section.id" />
        </section>
      </div>
    </div>
  </main>
</template>

<style scoped>
.updated {
  margin: 20px 0 0;
  font-size: 13px;
  color: var(--muted-foreground);
}

.legal-body {
  display: grid;
  grid-template-columns: minmax(0, 240px) minmax(0, 1fr);
  gap: 72px;
  border-top: 1px solid var(--border);
  padding-top: 44px;
}

.toc {
  position: sticky;
  /* Clears the floating header pill, which is 12px from the top and ~58px tall. */
  top: 92px;
  align-self: start;
}

.toc-title {
  margin: 0 0 14px;
  font-size: 11px;
  font-weight: 700;
  letter-spacing: 0.06em;
  text-transform: uppercase;
  color: var(--muted-foreground);
}

.toc ol {
  list-style: none;
  margin: 0;
  padding: 0;
  counter-reset: none;
}

.toc a {
  display: flex;
  gap: 10px;
  padding: 6px 0;
  font-size: 13px;
  line-height: 1.5;
  color: var(--muted-foreground);
}

.toc a:hover {
  color: var(--primary);
}

.toc-number {
  flex-shrink: 0;
  width: 16px;
  font-variant-numeric: tabular-nums;
}

.prose {
  max-width: 680px;
  min-width: 0;
}

/* `scroll-margin` rather than padding: the anchor target has to clear the
   sticky header when you arrive from the contents list. */
.prose section {
  scroll-margin-top: 92px;
}

.prose section + section {
  margin-top: 52px;
}

.prose h2 {
  display: flex;
  gap: 12px;
  margin: 0 0 18px;
  font-size: 24px;
  font-weight: 500;
  letter-spacing: -0.02em;
  line-height: 1.25;
}

.section-number {
  flex-shrink: 0;
  width: 22px;
  padding-top: 5px;
  font-size: 13px;
  font-weight: 500;
  color: var(--primary);
  font-variant-numeric: tabular-nums;
}

.prose :deep(h3) {
  margin: 30px 0 10px;
  font-size: 15px;
  font-weight: 600;
  letter-spacing: -0.01em;
}

.prose :deep(p) {
  margin: 0 0 15px;
  font-size: 14.5px;
  line-height: 1.85;
  color: var(--muted-foreground);
}

.prose :deep(ul) {
  margin: 0 0 15px;
  padding: 0;
  list-style: none;
}

.prose :deep(li) {
  position: relative;
  margin: 0 0 9px;
  padding-left: 20px;
  font-size: 14.5px;
  line-height: 1.8;
  color: var(--muted-foreground);
}

.prose :deep(li)::before {
  content: "";
  position: absolute;
  left: 3px;
  top: 11px;
  width: 5px;
  height: 5px;
  border-radius: 50%;
  background: var(--primary);
}

.prose :deep(strong) {
  color: var(--foreground);
  font-weight: 600;
}

.prose :deep(a) {
  color: var(--primary);
  text-decoration: underline;
  text-underline-offset: 4px;
  overflow-wrap: anywhere;
}

/* Unresolved facts — company name, jurisdiction, addresses. Styled loudly so a
   document cannot be published with one still in it. */
.prose :deep(.todo) {
  padding: 1px 7px;
  border-radius: 5px;
  background: #fdf0d5;
  box-shadow: inset 0 0 0 1px #e8c97a;
  color: #7a5a12;
  font-size: 13px;
  font-weight: 600;
  white-space: nowrap;
}

.prose :deep(.callout) {
  margin: 0 0 15px;
  padding: 16px 18px;
  border-radius: 14px;
  background: #f3f7f1;
  box-shadow: inset 0 0 0 1px var(--border);
}

.prose :deep(.callout p) {
  margin: 0;
  font-size: 14px;
}

.prose :deep(.callout p + p) {
  margin-top: 10px;
}

@media (max-width: 899px) {
  .legal-body {
    grid-template-columns: 1fr;
    gap: 36px;
    padding-top: 32px;
  }
  .toc {
    position: static;
    padding-bottom: 28px;
    border-bottom: 1px solid var(--border);
  }
  .prose h2 {
    font-size: 21px;
  }
}
</style>
