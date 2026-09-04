// Single source of truth for the section list — the sidebar, the mobile
// top nav, and the scrollspy all read from here.
export const navGroups = [
  {
    label: 'Start here',
    items: [
      { id: 'overview', label: 'What is Meadow?' },
      { id: 'layout', label: 'Project layout' },
      { id: 'architecture', label: 'Architecture overview' },
    ],
  },
  {
    label: 'Core concepts',
    items: [
      { id: 'state', label: 'State management' },
      { id: 'patterns', label: 'Design patterns' },
    ],
  },
  {
    label: 'Systems',
    items: [
      { id: 'music', label: 'Music & Apple Music' },
      { id: 'map', label: 'Map & location' },
      { id: 'backends', label: 'Backends & persistence' },
      { id: 'gameplay', label: 'Gameplay systems' },
      { id: 'design', label: 'Design system & Liquid Glass' },
    ],
  },
  {
    label: 'Hands on',
    items: [
      { id: 'run', label: 'Run it on your iPhone' },
      { id: 'roadmap', label: 'Where Meadow goes next' },
    ],
  },
]

export const flatNav = navGroups.flatMap((g) => g.items)
