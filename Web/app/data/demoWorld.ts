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

export interface DemoPerson {
  id: string;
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
 * Mirrors `GameRules` in the iOS app: a seed appears at 150 m, shows its song
 * at 80 m, and can be taken at 50 m.
 *
 * One deliberate difference: the app hides seeds beyond 150 m entirely, while
 * the demo keeps them as unopened dots so a visitor can see where to walk.
 */
export const GAME_RULES = {
  discoveryRadius: 150,
  revealRadius: 80,
  collectRadius: 50,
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
  { id: "you", displayName: "You", handle: "you", initials: "YO", tint: "#3fd968" },
  { id: "joanne", displayName: "Joanne Xue", handle: "joannex", initials: "JX", tint: "#c86bd4" },
  { id: "marcus", displayName: "Marcus Bell", handle: "marcusb", initials: "MB", tint: "#4aa3ff" },
  { id: "priya", displayName: "Priya Raman", handle: "priyar", initials: "PR", tint: "#ff9d4a" },
  { id: "sam", displayName: "Sam Okafor", handle: "samo", initials: "SO", tint: "#ffd24a" },
  { id: "noor", displayName: "Noor Haddad", handle: "noorh", initials: "NH", tint: "#5ad0c0" },
];

/**
 * Seven seeds, placed so the walk is the point.
 *
 * Exactly one sits inside the opening 80 m reveal radius (71 m away), so the map is never empty
 * and the first payoff is a few seconds away. Every other seed is beyond it —
 * visible as an anonymous dot, resolvable only by walking. If they all started
 * resolved the demo would have nothing to teach.
 */
export const PLANTED_SEEDS: DemoSeedSeed[] = [
  {
    id: "seed-lovemaze",
    trackId: "lovemaze",
    planterId: "joanne",
    message:
      "I stayed up until 5am for this album to come out. Still the best night I've had with headphones on.",
    offset: [42, 58],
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
    offset: [-196, -142],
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
    offset: [274, -168],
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
    offset: [-288, 206],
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
    offset: [352, 96],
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
    offset: [-150, -330],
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
    offset: [96, 376],
    pickUpCount: 4,
    likeCount: 246,
    plantedHoursAgo: 12,
    comments: [],
  },
];
