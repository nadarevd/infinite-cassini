/**
 * schema.org JSON-LD builders. Each takes what the page already shows and
 * returns a plain object, so nothing here can state a fact the page does not.
 */

interface QuestionAndAnswer {
  question: string
  answer: string
}

export function faqPageSchema(items: QuestionAndAnswer[], pageUrl: string) {
  return {
    '@type': 'FAQPage',
    '@id': `${pageUrl}#faq`,
    mainEntity: items.map(item => ({
      '@type': 'Question',
      name: item.question,
      acceptedAnswer: { '@type': 'Answer', text: item.answer },
    })),
  }
}

/** Home, then the current page. Every route is one level deep today. */
export function breadcrumbSchema(name: string, pageUrl: string) {
  return {
    '@context': 'https://schema.org',
    '@type': 'BreadcrumbList',
    itemListElement: [
      { '@type': 'ListItem', position: 1, name: 'Home', item: `${SITE_URL}/` },
      { '@type': 'ListItem', position: 2, name, item: pageUrl },
    ],
  }
}

/** "Pricing — Meadow" becomes "Pricing"; "Try Meadow — Demo" becomes "Try Meadow". */
export function breadcrumbName(title: string): string {
  return title.split(' — ')[0] ?? title
}
