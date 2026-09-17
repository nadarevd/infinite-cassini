/**
 * The Discord invite, in one place.
 *
 * It appears in the header, the footer and a section on the home page, and an
 * invite link is the kind of thing that gets revoked and reissued — three
 * copies would mean two of them quietly leading nowhere.
 */
export const DISCORD_INVITE = "https://discord.gg/3eS82jc6uR";

/** Every outbound link to it opens in a new tab and disowns the opener. */
export const DISCORD_LINK_ATTRS = {
  href: DISCORD_INVITE,
  target: "_blank",
  rel: "noopener noreferrer",
} as const;
