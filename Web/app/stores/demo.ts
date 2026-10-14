import { defineStore } from "pinia";
import {
  CATALOGUE,
  DEMO_CENTRE,
  DEMO_PLACE_NAME,
  GAME_RULES,
  PEOPLE,
  PLANTED_SEEDS,
  type DemoPerson,
  type DemoTrack,
} from "~/data/demoWorld";

/**
 * The demo's backend, running entirely in memory.
 *
 * Everything a server would own lives here: seeds, who planted them, likes,
 * comments, the garden, and the verdict on whether you may collect something.
 * Components read this and call actions; none of them compute a rule for
 * themselves, for the same reason the iOS app keeps `SeedReach` in one file —
 * two copies of a rule drift, and the copies disagree in front of a user.
 *
 * Nothing is persisted. Refresh is a new session, and the UI says so.
 */

export type GrowthStage = "sprout" | "bloom" | "tree";

/**
 * Mirrors `SeedReach` in the iOS app, minus `locationUnknown` — the demo
 * always knows where you are, because you are the one moving the pin.
 */
export type SeedReach =
  | "collectable"
  | "tooFar"
  | "expired"
  | "ownSeed"
  | "alreadyCollected";

/** Mirrors `SeedVisibility` plus the funnel's hidden band. */
export type SeedVisibility = "revealed" | "mystery" | "hidden";

export type CompassState =
  | { kind: "pointing"; seed: DemoSeed; metres: number; bearing: number }
  | { kind: "inRange"; seed: DemoSeed }
  | { kind: "noSeeds" };

export interface DemoComment {
  id: string;
  authorId: string;
  text: string;
  createdAt: number;
}

export interface DemoSeed {
  id: string;
  trackId: string;
  planterId: string;
  message?: string;
  lat: number;
  lng: number;
  createdAt: number;
  expiresAt: number;
  pickUpCount: number;
  likeCount: number;
  isLikedByMe: boolean;
  isCollectedByMe: boolean;
  collectedAt?: number;
  comments: DemoComment[];
  placeName: string;
}

const HOUR = 3600_000;

/** Metres per degree, near enough at Toronto's latitude for a park-sized map. */
const M_PER_DEG_LAT = 111_320;
const mPerDegLng = (lat: number) => M_PER_DEG_LAT * Math.cos((lat * Math.PI) / 180);

/** Offsets in metres from the map centre → a real coordinate. */
export function offsetToCoord(east: number, north: number) {
  return {
    lat: DEMO_CENTRE.lat + north / M_PER_DEG_LAT,
    lng: DEMO_CENTRE.lng + east / mPerDegLng(DEMO_CENTRE.lat),
  };
}

/** Flat-earth distance in metres. Fine over a few hundred metres. */
export function metresBetween(
  a: { lat: number; lng: number },
  b: { lat: number; lng: number },
) {
  const dLat = (a.lat - b.lat) * M_PER_DEG_LAT;
  const dLng = (a.lng - b.lng) * mPerDegLng(a.lat);
  return Math.sqrt(dLat * dLat + dLng * dLng);
}

/** `NearestSeed.coarseDistance`: 100 m steps under 10 km, never under 100 m. */
export function coarseDistance(metres: number) {
  const step = metres < 10_000 ? 100 : metres < 100_000 ? 1000 : 10_000;
  return Math.max(100, Math.round(metres / step) * step);
}

/** The compass's centre text: "400 m", "1.2 km", a whole kilometre as "1 km". */
export function compassLabel(metres: number) {
  if (metres < 1000) return `${metres} m`;
  return metres % 1000 === 0 ? `${metres / 1000} km` : `${(metres / 1000).toFixed(1)} km`;
}

/** A small stable hash, so a seed's rustle patch sits in the same place every session. */
function hashOf(text: string) {
  let hash = 0;
  for (const char of text) hash = (hash * 31 + char.charCodeAt(0)) >>> 0;
  return hash;
}

/** "180 m", "1.2 km" — the app's `walkLabel`. */
export function distanceLabel(metres: number) {
  return metres < 1000
    ? `${Math.round(metres)} m`
    : `${(metres / 1000).toFixed(1)} km`;
}

/** "3h ago", "2d ago" — the app's `relativeShort`. */
export function relativeShort(timestamp: number, now = Date.now()) {
  const seconds = Math.max(1, Math.round((now - timestamp) / 1000));
  if (seconds < 60) return "just now";
  const minutes = Math.round(seconds / 60);
  if (minutes < 60) return `${minutes}m ago`;
  const hours = Math.round(minutes / 60);
  if (hours < 24) return `${hours}h ago`;
  return `${Math.round(hours / 24)}d ago`;
}

/** "6d 23h left" — the app's `expiryLabel`. */
export function expiryLabel(expiresAt: number, now = Date.now()) {
  const remaining = expiresAt - now;
  if (remaining <= 0) return "expired";
  const hours = Math.floor(remaining / HOUR);
  const days = Math.floor(hours / 24);
  if (days > 0) return `${days}d ${hours % 24}h left`;
  const minutes = Math.floor((remaining % HOUR) / 60_000);
  if (hours > 0) return `${hours}h ${minutes}m left`;
  return `${minutes}m left`;
}

/** The app grows a seed with pickups, not with age. */
export function growthStage(pickUpCount: number): GrowthStage {
  if (pickUpCount < 3) return "sprout";
  if (pickUpCount < 10) return "bloom";
  return "tree";
}

/** The app's compact counts: 947, 1.2K, 3.4M. */
export function compactCount(value: number) {
  if (value >= 1_000_000) return `${(value / 1_000_000).toFixed(1)}M`.replace(".0M", "M");
  if (value >= 10_000) return `${Math.round(value / 1000)}K`;
  if (value >= 1000) return `${(value / 1000).toFixed(1)}K`.replace(".0K", "K");
  return `${value}`;
}

let idCounter = 0;
const nextId = (prefix: string) => `${prefix}-${Date.now().toString(36)}-${idCounter++}`;

export const useDemoStore = defineStore("demo", () => {
  // ── Session ────────────────────────────────────────
  const started = ref(false);
  const seeds = ref<DemoSeed[]>([]);
  const you = ref({ ...DEMO_CENTRE });
  /** Set while the walk animation is running, so the UI can wait for arrival. */
  const isWalking = ref(false);
  /**
   * Seeds that stay resolved wherever you stand: the ones you planted and the
   * ones you collected. Everything else resolves purely from distance. See
   * `isRevealed`.
   */
  const alwaysKnown = ref(new Set<string>());
  const plantsUsedThisWeek = ref(0);
  const nowPlaying = ref<{ seedId: string; isPlaying: boolean } | null>(null);

  const people = new Map<string, DemoPerson>(PEOPLE.map((p) => [p.id, p]));
  const tracks = new Map<string, DemoTrack>(CATALOGUE.map((t) => [t.id, t]));

  const person = (id: string) => people.get(id)!;
  const track = (id: string) => tracks.get(id)!;

  function start() {
    if (started.value) return;
    const now = Date.now();
    seeds.value = PLANTED_SEEDS.map((seed) => {
      const createdAt = now - seed.plantedHoursAgo * HOUR;
      const { lat, lng } = offsetToCoord(seed.offset[0], seed.offset[1]);
      return {
        id: seed.id,
        trackId: seed.trackId,
        planterId: seed.planterId,
        message: seed.message,
        lat,
        lng,
        createdAt,
        expiresAt: createdAt + GAME_RULES.freeSeedLifetimeHours * HOUR,
        pickUpCount: seed.pickUpCount,
        likeCount: seed.likeCount,
        isLikedByMe: false,
        isCollectedByMe: false,
        comments: seed.comments.map((comment) => ({
          id: nextId("comment"),
          authorId: comment.authorId,
          text: comment.text,
          createdAt: now - comment.hoursAgo * HOUR,
        })),
        placeName: DEMO_PLACE_NAME,
      };
    });
    you.value = { ...DEMO_CENTRE };
    alwaysKnown.value = new Set();
    justRevealed.value = new Set();
    hidden.value = new Set();
    plantsUsedThisWeek.value = 0;
    nowPlaying.value = null;
    started.value = true;
    applyFunnel();
  }

  function reset() {
    started.value = false;
    start();
  }

  // ── Derived ────────────────────────────────────────

  const distanceTo = (seed: DemoSeed) => metresBetween(you.value, seed);

  /**
   * The app's `MysteryFunnel`, as three bands.
   *
   * - **revealed**: you planted it, collected it, or once stood within the
   *   50 m reveal ring. It stays revealed for good, at any distance.
   * - **mystery**: within 500 m, at its real spot, as a "?" marker.
   * - **hidden**: past 550 m, or past 500 m if it was hidden already. Only
   *   the rustle says it is there.
   */
  const isRevealed = (seed: DemoSeed) =>
    seed.planterId === "you" || seed.isCollectedByMe || alwaysKnown.value.has(seed.id);

  const hidden = ref(new Set<string>());
  /** Seeds that crossed the ring this session: the marker flips once for each. */
  const justRevealed = ref(new Set<string>());

  function visibility(seed: DemoSeed): SeedVisibility {
    if (isRevealed(seed)) return "revealed";
    return hidden.value.has(seed.id) ? "hidden" : "mystery";
  }

  /** Re-run after every step: hide, unhide and reveal from where you stand. */
  function applyFunnel() {
    const nextHidden = new Set<string>();
    let revealedAny = false;
    const known = new Set(alwaysKnown.value);
    const flips = new Set(justRevealed.value);
    for (const seed of seeds.value) {
      if (isRevealed(seed)) continue;
      const metres = distanceTo(seed);
      if (metres <= GAME_RULES.revealRadius) {
        known.add(seed.id);
        flips.add(seed.id);
        revealedAny = true;
        continue;
      }
      if (
        metres > GAME_RULES.hideRadius ||
        (metres > GAME_RULES.discoveryRadius && hidden.value.has(seed.id))
      ) {
        nextHidden.add(seed.id);
      }
    }
    if (revealedAny) {
      alwaysKnown.value = known;
      justRevealed.value = flips;
    }
    const same =
      nextHidden.size === hidden.value.size && [...nextHidden].every((id) => hidden.value.has(id));
    if (!same) hidden.value = nextHidden;
  }

  /**
   * The rustle's areas (`RustlePatches`): one ~110 m patch per hidden seed,
   * offset from the seed by a fixed amount so the grass never marks its spot.
   */
  const rustleAreas = computed(() =>
    seeds.value
      .filter((seed) => visibility(seed) === "hidden")
      .map((seed, index) => {
        const angle = (hashOf(seed.id) % 360) * (Math.PI / 180);
        const shift = GAME_RULES.rustleAreaRadius * 0.45;
        const north = Math.cos(angle) * shift;
        const east = Math.sin(angle) * shift;
        return {
          id: seed.id,
          lat: seed.lat + north / M_PER_DEG_LAT,
          lng: seed.lng + east / mPerDegLng(seed.lat),
          radius: GAME_RULES.rustleAreaRadius,
          index,
        };
      }),
  );

  /**
   * The seed compass (`SeedCompass.state`): in range when something can be
   * collected where you stand, otherwise pointing at the nearest seed you
   * could still collect, coarsened the way the server does it (100 m steps,
   * eight compass points).
   */
  const compass = computed<CompassState>(() => {
    const candidates = seeds.value
      .filter((seed) => reach(seed) === "collectable" || reach(seed) === "tooFar")
      .map((seed) => ({ seed, metres: distanceTo(seed) }))
      .sort((a, b) => a.metres - b.metres);
    const nearest = candidates[0];
    if (!nearest) return { kind: "noSeeds" };
    if (nearest.metres <= GAME_RULES.collectRadius) return { kind: "inRange", seed: nearest.seed };
    const north = (nearest.seed.lat - you.value.lat) * M_PER_DEG_LAT;
    const east = (nearest.seed.lng - you.value.lng) * mPerDegLng(you.value.lat);
    const azimuth = ((Math.atan2(east, north) * 180) / Math.PI + 360) % 360;
    return {
      kind: "pointing",
      seed: nearest.seed,
      metres: coarseDistance(nearest.metres),
      bearing: (Math.round(azimuth / 45) * 45) % 360,
    };
  });

  /** The single source of truth for what you may do with a seed. */
  function reach(seed: DemoSeed): SeedReach {
    if (seed.isCollectedByMe) return "alreadyCollected";
    if (seed.planterId === "you") return "ownSeed";
    if (seed.expiresAt < Date.now()) return "expired";
    return distanceTo(seed) <= GAME_RULES.collectRadius ? "collectable" : "tooFar";
  }

  /** The copy that goes on the button. Owned here so it cannot drift. */
  function reachLabel(seed: DemoSeed): string {
    switch (reach(seed)) {
      case "collectable":
        return "Collect";
      case "tooFar":
        return "Too far away";
      case "expired":
        return "Expired";
      case "ownSeed":
        return "Your seed";
      case "alreadyCollected":
        return "Collected";
    }
  }

  /** A settled verdict is final — no amount of walking changes it. */
  const isSettled = (seed: DemoSeed) =>
    ["expired", "ownSeed", "alreadyCollected"].includes(reach(seed));

  const garden = computed(() =>
    seeds.value
      .filter((seed) => seed.isCollectedByMe)
      .sort((a, b) => (b.collectedAt ?? 0) - (a.collectedAt ?? 0)),
  );

  const myPlantedSeeds = computed(() =>
    seeds.value
      .filter((seed) => seed.planterId === "you")
      .sort((a, b) => b.createdAt - a.createdAt),
  );

  /** Nearest seed you could still collect — what "Walk to a seed" aims at. */
  const nearestCollectable = computed(() => {
    const candidates = seeds.value
      .filter((seed) => !seed.isCollectedByMe && seed.planterId !== "you")
      .map((seed) => ({ seed, metres: distanceTo(seed) }))
      .sort((a, b) => a.metres - b.metres);
    return candidates[0] ?? null;
  });

  const plantsLeft = computed(() =>
    Math.max(0, GAME_RULES.freeWeeklyDropLimit - plantsUsedThisWeek.value),
  );

  /** Catalogue entries not already planted by you, so the demo stays varied. */
  const plantableTracks = computed(() => {
    const mine = new Set(myPlantedSeeds.value.map((seed) => seed.trackId));
    return CATALOGUE.filter((entry) => !mine.has(entry.id));
  });

  // ── Actions ────────────────────────────────────────

  function moveTo(lat: number, lng: number) {
    you.value = { lat, lng };
    applyFunnel();
  }

  /** What the Now Playing pill shows: the last seed you opened. Silent: the
   *  demo has no licence for previews, so play only toggles the glyph. */
  function play(seedId: string) {
    nowPlaying.value = { seedId, isPlaying: true };
  }

  function togglePlaying() {
    if (nowPlaying.value) nowPlaying.value = { ...nowPlaying.value, isPlaying: !nowPlaying.value.isPlaying };
  }

  function toggleLike(seedId: string) {
    const seed = seeds.value.find((entry) => entry.id === seedId);
    if (!seed) return;
    seed.isLikedByMe = !seed.isLikedByMe;
    seed.likeCount += seed.isLikedByMe ? 1 : -1;
  }

  function addComment(seedId: string, text: string) {
    const trimmed = text.trim();
    const seed = seeds.value.find((entry) => entry.id === seedId);
    if (!seed || !trimmed) return;
    seed.comments.push({
      id: nextId("comment"),
      authorId: "you",
      text: trimmed,
      createdAt: Date.now(),
    });
  }

  /**
   * Returns the verdict it acted on, so callers can react without asking a
   * second time — between the question and the answer, you may have moved.
   */
  function collect(seedId: string): SeedReach {
    const seed = seeds.value.find((entry) => entry.id === seedId);
    if (!seed) return "expired";
    const verdict = reach(seed);
    if (verdict !== "collectable") return verdict;
    seed.isCollectedByMe = true;
    seed.collectedAt = Date.now();
    seed.pickUpCount += 1;
    return "collected" as SeedReach & "collected";
  }

  function plant(trackId: string, message: string, at: { lat: number; lng: number }) {
    const now = Date.now();
    const seed: DemoSeed = {
      id: nextId("seed"),
      trackId,
      planterId: "you",
      message: message.trim() || undefined,
      lat: at.lat,
      lng: at.lng,
      createdAt: now,
      expiresAt: now + GAME_RULES.freeSeedLifetimeHours * HOUR,
      pickUpCount: 0,
      likeCount: 0,
      isLikedByMe: false,
      isCollectedByMe: false,
      comments: [],
      placeName: DEMO_PLACE_NAME,
    };
    seeds.value.push(seed);
    // `Set` is not deeply reactive; replacing it is what notifies watchers.
    alwaysKnown.value = new Set(alwaysKnown.value).add(seed.id);
    plantsUsedThisWeek.value += 1;
    return seed;
  }

  return {
    // state
    started,
    seeds,
    you,
    isWalking,
    plantsUsedThisWeek,
    // lookups
    person,
    track,
    // derived
    garden,
    myPlantedSeeds,
    nearestCollectable,
    plantsLeft,
    plantableTracks,
    distanceTo,
    isRevealed,
    visibility,
    justRevealed,
    rustleAreas,
    compass,
    nowPlaying,
    reach,
    reachLabel,
    isSettled,
    // actions
    start,
    reset,
    moveTo,
    play,
    togglePlaying,
    toggleLike,
    addComment,
    collect,
    plant,
  };
});
