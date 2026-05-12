<template>
  <div class="space-y-4">
    <!-- Personal message card -->
    <BaseModule
      padding="p-0"
      surface-class="bg-meadow-canvas"
      border-class="border-meadow-lineStrong"
      :overflow-hidden="true"
    >
      <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
        <span>A note from the builder</span>
        <span class="text-meadow-lush text-xl"><3</span>
      </div>

      <div class="space-y-4 px-4 py-5 sm:px-5 sm:py-6">
        <p class="text-[14px] leading-[1.75] text-meadow-text">
          Hey! I just want to say <strong class="text-white">thank you</strong> for taking the time to help me out with testing this app.
        </p>

        <p class="text-[14px] leading-[1.75] text-meadow-text2">
          Ever since 2018, I dreamed about building <em>this specific application</em>. I remember my developer friends basically telling me "ngl, you need to learn a lot more than just the basics." So, I set myself a goal; I spent years studying and working to get to the point where I'm now a senior developer. This year marks <strong class="text-white">8 years of hard work</strong>.
        </p>

        <p class="text-[14px] leading-[1.75] text-meadow-text2">
          Be critical! You are testing the very early stages of <strong class="text-white">Meadow</strong>, an exploration app that helps you discover music. I'm fine-tuning the foundation on the web before I publish anything in the iOS App Store.
        </p>
      </div>
    </BaseModule>

    <!-- Discord CTA -->
    <BaseModule
      padding="p-0"
      surface-class="bg-meadow-panel2"
      border-class="border-meadow-line"
      :overflow-hidden="true"
    >
      <div class="flex items-center justify-between border-b border-meadow-line px-4 py-2.5 font-mono text-[11px] uppercase tracking-[0.16em] text-meadow-text3">
        <span>Feedback</span>
        <span>Bug · Idea · Comment</span>
      </div>

      <div class="flex items-center gap-4 px-4 py-4 sm:px-5">
        <!-- Discord blurple dot -->
        <div class="flex h-10 w-10 shrink-0 items-center justify-center border border-meadow-lineStrong bg-white">
          <svg class="h-5 w-5 fill-[#5865F2]" viewBox="0 0 24 24" aria-hidden="true">
            <path d="M20.317 4.37a19.791 19.791 0 0 0-4.885-1.515.074.074 0 0 0-.079.037c-.21.375-.444.864-.608 1.25a18.27 18.27 0 0 0-5.487 0 12.64 12.64 0 0 0-.617-1.25.077.077 0 0 0-.079-.037A19.736 19.736 0 0 0 3.677 4.37a.07.07 0 0 0-.032.027C.533 9.046-.32 13.58.099 18.057c.002.022.015.042.033.055A19.9 19.9 0 0 0 6.1 21.028a.077.077 0 0 0 .084-.028c.462-.63.874-1.295 1.226-1.994a.076.076 0 0 0-.041-.106 13.107 13.107 0 0 1-1.872-.892.077.077 0 0 1-.008-.128 10.2 10.2 0 0 0 .372-.292.074.074 0 0 1 .077-.01c3.928 1.793 8.18 1.793 12.062 0a.074.074 0 0 1 .078.01c.12.098.246.198.373.292a.077.077 0 0 1-.006.127 12.299 12.299 0 0 1-1.873.892.077.077 0 0 0-.041.107c.36.698.772 1.362 1.225 1.993a.076.076 0 0 0 .084.028 19.839 19.839 0 0 0 6.002-3.003.077.077 0 0 0 .032-.054c.5-5.177-.838-9.674-3.549-13.66a.061.061 0 0 0-.031-.03zM8.02 15.33c-1.183 0-2.157-1.085-2.157-2.419 0-1.333.956-2.419 2.157-2.419 1.21 0 2.176 1.096 2.157 2.42 0 1.333-.956 2.418-2.157 2.418zm7.975 0c-1.183 0-2.157-1.085-2.157-2.419 0-1.333.955-2.419 2.157-2.419 1.21 0 2.176 1.096 2.157 2.42 0 1.333-.946 2.418-2.157 2.418z"/>
          </svg>
        </div>

        <div class="min-w-0 flex-1">
          <p class="text-[13px] font-medium text-meadow-text">Got a bug, idea, or comment?</p>
          <a
            href="https://discord.gg/DqYb7k6SXD"
            target="_blank"
            rel="noopener noreferrer"
            class="font-mono text-[12px] text-meadow-lushBright underline underline-offset-2 transition hover:text-meadow-lush"
          >
            discord.gg/DqYb7k6SXD
          </a>
        </div>
      </div>
    </BaseModule>

    <!-- Sign-off -->
    <p class="px-1 text-right font-mono text-[12px] tracking-[0.06em] text-meadow-text3">
      — Denis, builder of Meadow
    </p>
  </div>
</template>

<script setup lang="ts">
import BaseModule from '@/components/base/BaseModule.vue';
</script>
