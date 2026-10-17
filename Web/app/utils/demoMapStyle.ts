import type { StyleSpecification } from "maplibre-gl";

/**
 * The demo's basemap: OpenStreetMap data through OpenFreeMap's vector tiles,
 * drawn in our own style so it reads like Apple Maps (MapKit's standard look)
 * in light and dark.
 *
 * Why this and not Apple's tiles: MapKit JS needs a signed token from a paid
 * Apple Developer account, and Apple Maps tiles may not be used outside it.
 * OpenFreeMap needs no key and no signup, allows commercial use, and asks only
 * for the OpenMapTiles and OpenStreetMap credit, which the map shows. The
 * style below is ours, so it carries no third-party style licence.
 *
 * Palettes are sampled from the app's own screenshots (iOS 26, standard map,
 * Toronto): a warm off-white ground, white roads, beige commercial blocks,
 * soft green parks and uppercase grey street names; and the slate-blue dark
 * variant with teal parks.
 */

export type MapAppearance = "light" | "dark";

const PALETTES = {
  light: {
    ground: "#f4f2ee",
    residential: "#efece6",
    commercial: "#f6ecd2",
    park: "#d3ecc4",
    wood: "#c6e4b4",
    water: "#a6d4f2",
    building: "#e7e3dd",
    buildingLine: "#d9d4cc",
    minor: "#ffffff",
    minorCasing: "#dcd8d0",
    major: "#ffffff",
    majorCasing: "#d2cdc3",
    highway: "#f8d48a",
    highwayCasing: "#e3b25d",
    path: "#e2ddd3",
    rail: "#c9c4bb",
    label: "#7a7770",
    labelHalo: "#f8f6f2",
    placeLabel: "#4c4a45",
    waterLabel: "#5d90b8",
    parkLabel: "#5a8b4c",
  },
  dark: {
    ground: "#2b3242",
    residential: "#2e3546",
    commercial: "#333a4b",
    park: "#1f4a42",
    wood: "#1d4a3f",
    water: "#1b3a5a",
    building: "#38415a",
    buildingLine: "#2f374c",
    minor: "#465068",
    minorCasing: "#2b3242",
    major: "#525d77",
    majorCasing: "#2b3242",
    highway: "#7d6a4a",
    highwayCasing: "#2b3242",
    path: "#3a4458",
    rail: "#4a5468",
    label: "#a3abbd",
    labelHalo: "#252b39",
    placeLabel: "#d0d5e0",
    waterLabel: "#7fa6cf",
    parkLabel: "#7fbf9e",
  },
} as const;

const FONT_REGULAR = ["Noto Sans Regular"];
const FONT_BOLD = ["Noto Sans Bold"];

/** Width ramps (px at zoom), exponential the way road widths grow on a map. */
/** The road or place name, in Latin script where OSM has it. */
const NAME = ["coalesce", ["get", "name:latin"], ["get", "name"], ""];

const width = (stops: [number, number][]) =>
  ["interpolate", ["exponential", 1.4], ["zoom"], ...stops.flat()] as unknown as number;

const MINOR = ["minor", "service", "track"];
const MAJOR = ["primary", "secondary", "tertiary", "trunk"];

export function demoMapStyle(appearance: MapAppearance): StyleSpecification {
  const c = PALETTES[appearance];
  return {
    version: 8,
    glyphs: "https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf",
    sources: {
      osm: {
        type: "vector",
        url: "https://tiles.openfreemap.org/planet",
        attribution:
          '<a href="https://openfreemap.org" target="_blank" rel="noopener">OpenFreeMap</a> <a href="https://www.openmaptiles.org/" target="_blank" rel="noopener">© OpenMapTiles</a> Data from <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">OpenStreetMap</a>',
      },
    },
    layers: [
      { id: "ground", type: "background", paint: { "background-color": c.ground } },
      {
        id: "residential",
        type: "fill",
        source: "osm",
        "source-layer": "landuse",
        filter: ["in", ["get", "class"], ["literal", ["residential", "suburb", "neighbourhood"]]],
        paint: { "fill-color": c.residential },
      },
      {
        id: "commercial",
        type: "fill",
        source: "osm",
        "source-layer": "landuse",
        filter: ["in", ["get", "class"], ["literal", ["commercial", "retail", "school", "university", "college", "hospital"]]],
        paint: { "fill-color": c.commercial },
      },
      {
        id: "park",
        type: "fill",
        source: "osm",
        "source-layer": "park",
        paint: { "fill-color": c.park },
      },
      {
        id: "green",
        type: "fill",
        source: "osm",
        "source-layer": "landcover",
        filter: ["in", ["get", "class"], ["literal", ["grass", "wood", "farmland"]]],
        paint: { "fill-color": ["match", ["get", "class"], "wood", c.wood, c.park] },
      },
      {
        id: "pitch",
        type: "fill",
        source: "osm",
        "source-layer": "landuse",
        filter: ["in", ["get", "class"], ["literal", ["pitch", "playground", "cemetery"]]],
        paint: { "fill-color": c.park },
      },
      {
        id: "water",
        type: "fill",
        source: "osm",
        "source-layer": "water",
        paint: { "fill-color": c.water },
      },
      {
        id: "path",
        type: "line",
        source: "osm",
        "source-layer": "transportation",
        minzoom: 15,
        filter: ["in", ["get", "class"], ["literal", ["path", "pedestrian"]]],
        paint: { "line-color": c.path, "line-width": width([[15, 1], [18, 3]]) },
      },
      {
        id: "rail",
        type: "line",
        source: "osm",
        "source-layer": "transportation",
        filter: ["in", ["get", "class"], ["literal", ["rail", "transit"]]],
        paint: { "line-color": c.rail, "line-width": width([[13, 0.8], [18, 2]]) },
      },
      {
        id: "minor-casing",
        type: "line",
        source: "osm",
        "source-layer": "transportation",
        filter: ["in", ["get", "class"], ["literal", MINOR]],
        layout: { "line-cap": "round", "line-join": "round" },
        paint: { "line-color": c.minorCasing, "line-width": width([[13, 1.5], [16, 6], [18, 17]]) },
      },
      {
        id: "major-casing",
        type: "line",
        source: "osm",
        "source-layer": "transportation",
        filter: ["in", ["get", "class"], ["literal", MAJOR]],
        layout: { "line-cap": "round", "line-join": "round" },
        paint: { "line-color": c.majorCasing, "line-width": width([[12, 2.5], [16, 10], [18, 26]]) },
      },
      {
        id: "highway-casing",
        type: "line",
        source: "osm",
        "source-layer": "transportation",
        filter: ["==", ["get", "class"], "motorway"],
        layout: { "line-cap": "round", "line-join": "round" },
        paint: { "line-color": c.highwayCasing, "line-width": width([[10, 2], [16, 13], [18, 30]]) },
      },
      {
        id: "minor",
        type: "line",
        source: "osm",
        "source-layer": "transportation",
        filter: ["in", ["get", "class"], ["literal", MINOR]],
        layout: { "line-cap": "round", "line-join": "round" },
        paint: { "line-color": c.minor, "line-width": width([[13, 0.8], [16, 4.5], [18, 14]]) },
      },
      {
        id: "major",
        type: "line",
        source: "osm",
        "source-layer": "transportation",
        filter: ["in", ["get", "class"], ["literal", MAJOR]],
        layout: { "line-cap": "round", "line-join": "round" },
        paint: { "line-color": c.major, "line-width": width([[12, 1.5], [16, 8], [18, 22]]) },
      },
      {
        id: "highway",
        type: "line",
        source: "osm",
        "source-layer": "transportation",
        filter: ["==", ["get", "class"], "motorway"],
        layout: { "line-cap": "round", "line-join": "round" },
        paint: { "line-color": c.highway, "line-width": width([[10, 1], [16, 10], [18, 26]]) },
      },
      {
        id: "building",
        type: "fill",
        source: "osm",
        "source-layer": "building",
        minzoom: 14,
        paint: {
          "fill-color": c.building,
          "fill-outline-color": c.buildingLine,
          "fill-opacity": ["interpolate", ["linear"], ["zoom"], 14, 0, 15, 1],
        },
      },
      {
        id: "water-name",
        type: "symbol",
        source: "osm",
        "source-layer": "water_name",
        layout: { "text-field": NAME, "text-font": FONT_REGULAR, "text-size": 12 },
        paint: { "text-color": c.waterLabel, "text-halo-color": c.labelHalo, "text-halo-width": 1 },
      },
      {
        id: "park-name",
        type: "symbol",
        source: "osm",
        "source-layer": "park",
        minzoom: 14,
        filter: ["==", ["geometry-type"], "Point"],
        layout: {
          "text-field": NAME,
          "text-font": FONT_BOLD,
          "text-size": 11,
          "text-max-width": 7,
        },
        paint: { "text-color": c.parkLabel, "text-halo-color": c.labelHalo, "text-halo-width": 1 },
      },
      {
        // Apple's street names: uppercase, tracked out, grey, along the road.
        id: "street-name",
        type: "symbol",
        source: "osm",
        "source-layer": "transportation_name",
        minzoom: 13.5,
        filter: ["in", ["get", "class"], ["literal", [...MINOR, ...MAJOR, "motorway"]]],
        layout: {
          "symbol-placement": "line",
          "text-field": ["upcase", NAME],
          "text-font": FONT_BOLD,
          "text-size": ["interpolate", ["linear"], ["zoom"], 14, 9, 17, 12],
          "text-letter-spacing": 0.12,
          "text-max-angle": 30,
        },
        paint: { "text-color": c.label, "text-halo-color": c.labelHalo, "text-halo-width": 1.2 },
      },
      {
        id: "place-name",
        type: "symbol",
        source: "osm",
        "source-layer": "place",
        filter: ["in", ["get", "class"], ["literal", ["neighbourhood", "suburb", "quarter"]]],
        layout: {
          "text-field": ["upcase", NAME],
          "text-font": FONT_BOLD,
          "text-size": 11,
          "text-letter-spacing": 0.14,
          "text-max-width": 8,
        },
        paint: { "text-color": c.placeLabel, "text-halo-color": c.labelHalo, "text-halo-width": 1.4 },
      },
    ],
  } as StyleSpecification;
}
