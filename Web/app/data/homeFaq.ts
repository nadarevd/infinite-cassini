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
      "A seed is a song someone plants at their real location, with an optional personal note. It shows on your map as an unopened seed once you are within 150 metres. Within 80 metres you can see which song it is and hear a 30-second preview, and within 50 metres you can collect it.",
  },
  {
    question: "Do I need an Apple Music subscription?",
    answer:
      "No. Meadow plays 30-second previews from Apple’s free catalogue, which needs no subscription or account. To hear the whole song, open it in Apple Music from the seed.",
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

