/**
 * Who built Meadow.
 *
 * One entry today. The shape is what matters: adding somebody is appending an
 * object here — no markup, no page edits — and every link is optional, so a
 * person with only a GitHub is not a special case.
 */

export type TeamLinkKind = "portfolio" | "linkedin" | "github" | "email";

export interface TeamMember {
  id: string;
  name: string;
  /** What they did, not a job title borrowed from a bigger company. */
  role: string;
  /** One or two lines. Optional — a wall of bios reads as padding. */
  bio?: string;
  /** File in `public/images/team`, without extension. */
  photo?: string;
  /** Fallback when there is no photo, and the alt text's initials. */
  initials: string;
  location?: string;
  links: Partial<Record<TeamLinkKind, string>>;
}

export const TEAM: TeamMember[] = [
  {
    id: "nadarevd",
    name: "Denis Nadarevic",
    role: "Designer & developer",
    bio: "Designs usable interfaces for legacy and modern UIs, and builds them. Also likes the outdoors, which is most of where Meadow came from.",
    photo: "nadarevd",
    initials: "DN",
    location: "Toronto, ON",
    links: {
      portfolio: "https://www.nadarevd.com/",
      linkedin: "https://www.linkedin.com/in/nadarevd/",
      github: "https://github.com/nadarevd",
    },
  },
];
