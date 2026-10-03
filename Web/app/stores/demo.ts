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
    plantsUsedThisWeek.value = 0;
    started.value = true;
  }

  function reset() {
    started.value = false;
    start();
  }

  // ── Derived ────────────────────────────────────────

  const distanceTo = (seed: DemoSeed) => metresBetween(you.value, seed);

  /**
   * Discovery follows the radius in both directions.
   *
   * A seed resolves when you are inside the 80 m reveal radius and goes back to being an
   * anonymous dot when you leave. The radius is the whole mechanic, and a map
   * that accumulated permanently-open seeds stopped demonstrating it after the
   * first minute of walking. It also made the radius look decorative:
   * everything inside it and everything you had ever passed looked the same.
   *
   * Two exceptions, both because the knowledge is yours rather than the map's:
   * a seed you planted and a seed you have collected stay resolved anywhere.
   */
  const isRevealed = (seed: DemoSeed) =>
    seed.planterId === "you" ||
    seed.isCollectedByMe ||
    alwaysKnown.value.has(seed.id) ||
    distanceTo(seed) <= GAME_RULES.revealRadius;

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
    reach,
    reachLabel,
    isSettled,
    // actions
    start,
    reset,
    moveTo,
    toggleLike,
    addComment,
    collect,
    plant,
  };
});
