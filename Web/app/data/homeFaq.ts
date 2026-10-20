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
      "A seed is a song someone plants at their real location, with an optional personal note. Within 500 metres it shows on your map as a mystery. Walk within 50 metres and the song reveals itself for good: you can hear a 30-second preview and collect it.",
  },
  {
    question: "Do I need an Apple Music subscription?",
    answer:
      "No. Meadow plays 30-second previews from Apple’s free catalogue, which needs no subscription or account. To hear the whole song, open it in Apple Music from the seed.",
  },
  {
    question: "Is collecting really free?",
    answer:
      "Yes. There is no collecting limit and no garden cap, and Meadow is free to use. Meadow+ is an optional subscription. During the beta every seed stays on the map for 30 days. After paid launch, seeds from free accounts last 5 days and Meadow+ seeds last 30. Anyone who collects a seed keeps it.",
  },
  {
    question: "Can I browse songs in another city?",
    answer:
      "No. You have to be physically nearby to discover a seed. Meadow is made for finding music by going to the places where people left it.",
  },
  {
    question: "What happens when a seed expires?",
    answer:
      "It disappears from the map (after 5 days on a free account, or 30 days with Meadow+, which every beta member has), but anyone who collected it keeps it in their garden.",
  },
  {
    question: "When can I get Meadow?",
    answer:
      "On the App Store from 4 November 2026. Until then, join the public beta on TestFlight: install Apple's free TestFlight app on an iPhone with iOS 26.2 or later, then open the Meadow invite link from this site. Android is not currently planned.",
  },
];

