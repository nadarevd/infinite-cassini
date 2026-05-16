const matchesPath = (path: string, target: string) => {
  return path === target || path.startsWith(`${target}/`);
};

export const TAB_PATHS = {
  explore: '/tabs/explore',
  garden: '/tabs/garden',
  stats: '/tabs/stats',
  profile: '/tabs/profile',
  account: '/tabs/account',
} as const;

export type PrimaryTabKey = 'explore' | 'garden' | 'stats' | 'profile';

export const buildGardenPath = (range?: string | null, seedId?: string | null) => {
  if (range && seedId) {
    return `${TAB_PATHS.garden}/${range}/${seedId}`;
  }

  if (range) {
    return `${TAB_PATHS.garden}/${range}`;
  }

  return TAB_PATHS.garden;
};

export const isExplorePath = (path: string) => matchesPath(path, TAB_PATHS.explore);

export const isGardenPath = (path: string) => matchesPath(path, TAB_PATHS.garden);

export const isStatsPath = (path: string) => matchesPath(path, TAB_PATHS.stats);

export const isProfilePath = (path: string) => {
  return matchesPath(path, TAB_PATHS.profile)
    || matchesPath(path, TAB_PATHS.account)
    || path.startsWith('/u/');
};