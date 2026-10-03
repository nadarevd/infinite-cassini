import type { FAQItem } from "~/components/BaseFAQAccordion.vue";

/**
 * The home page's questions. Rendered by HomeSections and serialised into the
 * home page's FAQPage JSON-LD, so what search engines read is exactly what a
 * visitor can open. Change the answer here and both follow.
 */
export const HOME_FAQ: FAQItem[] = [
  {
    question: "What is a seed?",
    answer:
      "A seed is a song someone plants at their real location, with an optional personal note. You can discover it within 200 metres, hear a 30-second preview, and collect it when you are within 25 metres.",
  },
  {
    question: "Do I need an Apple Music subscription?",
    answer:
      "No. Meadow’s Preview Catalog works without an Apple Music subscription. An Apple Music subscription is required to use the Apple Music catalogue provider and export playlists with Meadow+.",
  },
  {
    question: "Is collecting really free?",
    answer:
      "Yes. There is no daily collecting limit and no garden cap. Free accounts also get five plants each week, and those seeds stay in the world for seven days.",
  },
  {
    question: "Can I browse songs in another city?",
    answer:
      "No. You have to be physically nearby to discover a seed. Meadow is made for finding music by going to the places where people left it.",
  },
  {
    question: "What happens when a seed expires?",
    answer:
      "It disappears from the discovery map, but anyone who collected it keeps it in their garden. Free seeds last seven days; seeds planted with Meadow+ last thirty days.",
  },
  {
    question: "When can I get Meadow?",
    answer:
      "Meadow is coming to iOS. There is no public App Store listing yet. Request launch updates to hear when it is available. Android is not currently planned.",
  },
];

