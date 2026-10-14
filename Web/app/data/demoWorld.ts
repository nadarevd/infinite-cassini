/**
 * The demo's world, stated once.
 *
 * Everything here is fixed content: the catalogue you can plant from, the
 * people who planted the seeds already on the map, and where those seeds are.
 * No network, no backend — `stores/demo.ts` loads this at session start and
 * owns every mutation after that.
 *
 * Rules and copy are mirrored from the iOS app (`Meadow/Models/Seed.swift`,
 * `Meadow/Design/DesignSystem.swift`) so the demo cannot drift from the thing
 * it is demonstrating.
 */

export interface DemoTrack {
  id: string;
  title: string;
  artist: string;
  album: string;
  /** File in `public/images`, without extension. */
  art: string;
  /**
   * Left null on purpose. The app plays 30-second previews from Apple's
   * catalogue; the web demo has no licence for that, so the player shows the
   * interaction without sound. Fill this in and `DemoSeedPlayer` will use it.
   */
  previewUrl: string | null;
}

/** Marker skins drawn from Figma `Meadow/Markers` (383:138), circle shape. */
export type MarkerSkin = "matte" | "glossy" | "metallic-gold" | "frosted-glass" | "cherry-blossom";

export interface DemoPerson {
  id: string;
  /** The planter's marker skin: every seed they plant wears it. */
  skin: MarkerSkin;
  displayName: string;
  handle: string;
  /** Two initials; the demo draws avatars rather than shipping face photos. */
  initials: string;
  /** Background for the drawn avatar. */
  tint: string;
}

export interface DemoSeedSeed {
  id: string;
  trackId: string;
  planterId: string;
  message?: string;
  /** Metres east/north of the map centre — readable, and easy to retune. */
  offset: [east: number, north: number];
  pickUpCount: number;
  likeCount: number;
  /** Hours since planting, used for "3h ago" and the expiry countdown. */
  plantedHoursAgo: number;
  comments: { authorId: string; text: string; hoursAgo: number }[];
}

/** Trinity Bellwoods, Toronto. Paths, trees, and a legible shape at zoom 16. */
export const DEMO_CENTRE = { lat: 43.6465, lng: -79.4133 };

/** The place name the app would have stamped on these seeds when planted. */
export const DEMO_PLACE_NAME = "Trinity Bellwoods";

/**
 * Mirrors `GameRules` and `MysteryFunnel` in the iOS app (0.3.0): a seed
 * appears as a mystery "?" marker within 500 m, reveals its song within 50 m
 * and stays revealed for good, and can be collected at the same 50 m: one
 * ring. Beyond 500 m only the rustle (grass in the seed's area) says a seed is
 * there; a mystery goes back to the rustle only past 550 m, so walking along
 * the edge does not flicker.
 */
export const GAME_RULES = {
  discoveryRadius: 500,
  hideRadius: 550,
  revealRadius: 50,
  collectRadius: 50,
  /** `Rustle.placementFraction` of the seed's area, and the area's radius. */
  rustleAreaRadius: 110,
  freeWeeklyDropLimit: 10,
  freeSeedLifetimeHours: 7 * 24,
} as const;

export const CATALOGUE: DemoTrack[] = [
  {
    id: "pinkwhite",
    title: "Pink + White",
    artist: "Frank Ocean",
    album: "Blonde",
    art: "pinkwhite",
    previewUrl: null,
  },
  {
    id: "lovemaze",
    title: "Love Maze",
    artist: "BTS",
    album: "Love Yourself 轉 'Tear'",
    art: "lovemaze",
    previewUrl: null,
  },
  {
    id: "seaofcloud",
    title: "Sea of Cloud",
    artist: "Nujabes",
    album: "Modal Soul",
    art: "seaofcloud",
    previewUrl: null,
  },
  {
    id: "volumealpha",
    title: "Haggstrom",
    artist: "C418",
    album: "Minecraft — Volume Alpha",
    art: "volumealpha",
    previewUrl: null,
  },
  {
    id: "nightjob",
    title: "Night Job",
    artist: "Bas feat. J. Cole",
    album: "Milky Way",
    art: "nightjob",
    previewUrl: null,
  },
  {
    id: "sos",
    title: "Good Days",
    artist: "SZA",
    album: "SOS",
    art: "sos",
    previewUrl: null,
  },
  {
    id: "crazyform",
    title: "Crazy Form",
    artist: "ATEEZ",
    album: "The World Ep.2",
    art: "crazyform",
    previewUrl: null,
  },
  {
    id: "iceman",
    title: "Iceman",
    artist: "Drake",
    album: "For All The Dogs",
    art: "iceman",
    previewUrl: null,
  },
  {
    id: "thankmelater",
    title: "Over",
    artist: "Drake",
    album: "Thank Me Later",
    art: "thankmelater",
    previewUrl: null,
  },
  {
    id: "deathofpeaceofmind",
    title: "Peace of Mind",
    artist: "Bad Omens",
    album: "The Death of Peace of Mind",
    art: "deathofpeaceofmind",
    previewUrl: null,
  },
];

export const PEOPLE: DemoPerson[] = [
  { id: "you", skin: "matte", displayName: "You", handle: "you", initials: "YO", tint: "#3fd968" },
  { id: "joanne", skin: "cherry-blossom", displayName: "Joanne Xue", handle: "joannex", initials: "JX", tint: "#c86bd4" },
  { id: "marcus", skin: "glossy", displayName: "Marcus Bell", handle: "marcusb", initials: "MB", tint: "#4aa3ff" },
  { id: "priya", skin: "frosted-glass", displayName: "Priya Raman", handle: "priyar", initials: "PR", tint: "#ff9d4a" },
  { id: "sam", skin: "matte", displayName: "Sam Okafor", handle: "samo", initials: "SO", tint: "#ffd24a" },
  { id: "noor", skin: "metallic-gold", displayName: "Noor Haddad", handle: "noorh", initials: "NH", tint: "#5ad0c0" },
];

/**
 * Nine seeds across the three bands, placed so the walk is the point.
 *
 * Six sit inside the 500 m discovery radius as mysteries, the nearest 71 m
 * away, so the first reveal is one short walk. Three sit beyond it, where the
 * map shows only their rustle; walking toward the grass brings them in. None
 * starts inside the 50 m ring: if they started revealed the demo would have
 * nothing to teach.
 */
export const PLANTED_SEEDS: DemoSeedSeed[] = [
  {
    id: "seed-lovemaze",
    trackId: "lovemaze",
    planterId: "joanne",
    message:
      "I stayed up until 5am for this album to come out. Still the best night I've had with headphones on.",
    offset: [40, 58],
    pickUpCount: 12,
    likeCount: 1284,
    plantedHoursAgo: 96,
    comments: [
      { authorId: "marcus", text: "this one got me through a whole winter", hoursAgo: 40 },
      { authorId: "noor", text: "found it on my run, made me stop and sit down", hoursAgo: 9 },
    ],
  },
  {
    id: "seed-seaofcloud",
    trackId: "seaofcloud",
    planterId: "marcus",
    message: "For whoever's walking through here at golden hour. You're welcome.",
    offset: [-170, -120],
    pickUpCount: 6,
    likeCount: 312,
    plantedHoursAgo: 30,
    comments: [
      { authorId: "priya", text: "golden hour confirmed. perfect.", hoursAgo: 6 },
    ],
  },
  {
    id: "seed-pinkwhite",
    trackId: "pinkwhite",
    planterId: "priya",
    message: "My sister and I used to sit on this hill and play this on one earbud each.",
    offset: [225, -150],
    pickUpCount: 21,
    likeCount: 2140,
    plantedHoursAgo: 52,
    comments: [
      { authorId: "sam", text: "ok this made me call my brother", hoursAgo: 20 },
      { authorId: "joanne", text: "the hill is the right place for this one", hoursAgo: 14 },
    ],
  },
  {
    id: "seed-volumealpha",
    trackId: "volumealpha",
    planterId: "sam",
    message: "Left this by the trees because it sounds like being eleven years old.",
    offset: [-255, 190],
    pickUpCount: 2,
    likeCount: 88,
    plantedHoursAgo: 8,
    comments: [],
  },
  {
    id: "seed-nightjob",
    trackId: "nightjob",
    planterId: "noor",
    message: "Walked home to this after a closing shift. The city was completely empty.",
    offset: [320, 90],
    pickUpCount: 9,
    likeCount: 604,
    plantedHoursAgo: 18,
    comments: [
      { authorId: "marcus", text: "closing shift anthem, no notes", hoursAgo: 3 },
    ],
  },
  {
    id: "seed-sos",
    trackId: "sos",
    planterId: "joanne",
    message: "Planted on a good day, for a good day.",
    offset: [-110, -380],
    pickUpCount: 15,
    likeCount: 1760,
    plantedHoursAgo: 64,
    comments: [],
  },
  {
    id: "seed-crazyform",
    trackId: "crazyform",
    planterId: "priya",
    message: "Ran the whole park to this. Twice.",
    offset: [-200, -510],
    pickUpCount: 4,
    likeCount: 246,
    plantedHoursAgo: 12,
    comments: [],
  },
  {
    id: "seed-iceman",
    trackId: "iceman",
    planterId: "marcus",
    message: "Late walk, cold hands, this on repeat.",
    offset: [-160, 520],
    pickUpCount: 7,
    likeCount: 431,
    plantedHoursAgo: 22,
    comments: [],
  },
  {
    id: "seed-thankmelater",
    trackId: "thankmelater",
    planterId: "noor",
    message: "First song I ever bought. Leaving it where I first heard it.",
    offset: [120, -560],
    pickUpCount: 3,
    likeCount: 157,
    plantedHoursAgo: 40,
    comments: [],
  },
];
