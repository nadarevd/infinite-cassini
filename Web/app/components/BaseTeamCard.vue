<script setup lang="ts">
import { Globe, Mail, MapPin } from "@lucide/vue";
import type { TeamLinkKind, TeamMember } from "~/data/team";

/**
 * One person.
 *
 * A photo is optional: without one the circle falls back to initials, so a new
 * name can go up before anybody has found a picture they like.
 */
defineProps<{ member: TeamMember }>();

/**
 * Lucide v1 dropped its brand icons, so GitHub and LinkedIn are drawn here.
 * Portfolio and email stay on the icon set — they are concepts, not brands.
 */
const LABELS: Record<TeamLinkKind, string> = {
  portfolio: "Portfolio",
  linkedin: "LinkedIn",
  github: "GitHub",
  email: "Email",
};

const order: TeamLinkKind[] = ["portfolio", "linkedin", "github", "email"];
</script>

<template>
  <article class="member">
    <div class="portrait">
      <img
        v-if="member.photo"
        :src="`/images/team/${member.photo}.jpg`"
        :alt="member.name"
        width="220"
        height="220"
        loading="lazy"
      />
      <span v-else class="initials" aria-hidden="true">{{ member.initials }}</span>
    </div>

    <h2 class="name">{{ member.name }}</h2>
    <p class="role">{{ member.role }}</p>
    <p v-if="member.location" class="location">
      <MapPin :size="12" />{{ member.location }}
    </p>
    <p v-if="member.bio" class="bio">{{ member.bio }}</p>

    <ul class="links">
      <li v-for="kind in order" :key="kind">
        <a
          v-if="member.links[kind]"
          :href="member.links[kind]"
          class="link"
          target="_blank"
          rel="noopener noreferrer"
          :aria-label="`${member.name} on ${LABELS[kind]}`"
        >
          <Globe v-if="kind === 'portfolio'" :size="17" />
          <Mail v-else-if="kind === 'email'" :size="17" />

          <svg
            v-else-if="kind === 'linkedin'"
            width="16"
            height="16"
            viewBox="0 0 24 24"
            fill="currentColor"
            aria-hidden="true"
          >
            <path
              d="M20.45 20.45h-3.56v-5.57c0-1.33-.02-3.04-1.85-3.04-1.85 0-2.14 1.45-2.14 2.94v5.67H9.35V9h3.42v1.56h.05a3.75 3.75 0 0 1 3.37-1.85c3.6 0 4.27 2.37 4.27 5.46v6.28ZM5.34 7.43a2.07 2.07 0 1 1 0-4.14 2.07 2.07 0 0 1 0 4.14Zm1.78 13.02H3.55V9h3.57v11.45ZM22.22 0H1.77C.79 0 0 .77 0 1.73v20.54C0 23.23.79 24 1.77 24h20.45c.98 0 1.78-.77 1.78-1.73V1.73C24 .77 23.2 0 22.22 0Z"
            />
          </svg>

          <svg
            v-else
            width="17"
            height="17"
            viewBox="0 0 24 24"
            fill="currentColor"
            aria-hidden="true"
          >
            <path
              d="M12 .3a12 12 0 0 0-3.8 23.4c.6.1.8-.26.8-.57v-2c-3.34.72-4.04-1.61-4.04-1.61-.55-1.39-1.34-1.76-1.34-1.76-1.08-.75.09-.73.09-.73 1.2.09 1.83 1.24 1.83 1.24 1.07 1.83 2.81 1.3 3.5 1 .1-.78.42-1.31.76-1.61-2.67-.3-5.47-1.33-5.47-5.93 0-1.31.47-2.38 1.24-3.22-.14-.3-.54-1.52.1-3.18 0 0 1-.32 3.3 1.23a11.5 11.5 0 0 1 6 0c2.28-1.55 3.29-1.23 3.29-1.23.64 1.66.24 2.88.12 3.18a4.65 4.65 0 0 1 1.23 3.22c0 4.61-2.8 5.63-5.48 5.92.42.36.81 1.1.81 2.22v3.29c0 .31.2.68.81.57A12 12 0 0 0 12 .3Z"
            />
          </svg>
        </a>
      </li>
    </ul>
  </article>
</template>

<style scoped>
.member {
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
}

.portrait {
  display: grid;
  place-items: center;
  width: 190px;
  height: 190px;
  border-radius: 50%;
  background: #eceff1;
  overflow: hidden;
}

.portrait img {
  width: 100%;
  height: 100%;
  object-fit: cover;
  display: block;
}

.initials {
  color: #7b8a80;
  font-size: 46px;
  font-weight: 600;
  letter-spacing: -0.02em;
}

.name {
  margin: 22px 0 0;
  font-size: 17px;
  font-weight: 600;
  letter-spacing: -0.01em;
}

.role {
  margin: 5px 0 0;
  color: var(--muted-foreground);
  font-size: 14px;
}

.location {
  display: flex;
  align-items: center;
  gap: 5px;
  margin: 9px 0 0;
  color: var(--muted-foreground);
  font-size: 12px;
}

.bio {
  max-width: 320px;
  margin: 14px 0 0;
  color: var(--muted-foreground);
  font-size: 13px;
  line-height: 1.75;
}

.links {
  display: flex;
  gap: 8px;
  margin: 18px 0 0;
  padding: 0;
  list-style: none;
}

.link {
  display: grid;
  place-items: center;
  width: 38px;
  height: 38px;
  border: 1px solid var(--border);
  border-radius: 50%;
  color: var(--foreground);
  transition:
    color 160ms cubic-bezier(0.23, 1, 0.32, 1),
    border-color 160ms cubic-bezier(0.23, 1, 0.32, 1),
    transform 160ms cubic-bezier(0.23, 1, 0.32, 1);
}

.link:hover {
  color: var(--primary);
  border-color: var(--primary);
  transform: translateY(-2px);
}

@media (max-width: 600px) {
  .portrait {
    width: 158px;
    height: 158px;
  }
}
</style>
