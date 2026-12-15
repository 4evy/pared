<script lang="ts">
import { siGithub } from 'simple-icons';
import Brand from './Brand.svelte';
import ModeToggle from './ModeToggle.svelte';

let { docs = false }: { docs?: boolean } = $props();
const docsBar =
  'sticky top-0 z-30 border-b border-zinc-200 bg-white dark:border-zinc-800 dark:bg-zinc-950';

const base = import.meta.env.BASE_URL;
</script>

<header class={docs ? docsBar : undefined}>
  <div
    class="mx-auto flex w-9/10 items-center text-[0.9375rem] font-medium {docs ? 'h-16 max-w-280 lg:h-18' : 'max-w-6xl flex-wrap max-md:gap-y-2 max-md:pt-4 md:min-h-21'}"
  >
    <Brand />
    {#if docs}
      <a
        class="mr-auto flex min-h-9 items-center tracking-tight text-zinc-700 hover:text-pink-700 sm:text-lg dark:text-zinc-300 dark:hover:text-pink-400"
        href={`${base}docs/`}
        ><span aria-hidden="true" class="mx-2 font-light text-zinc-400 md:mx-4"
          >/</span
        ><span class="sm:hidden">Docs</span
        ><span class="max-sm:hidden">Documentation</span></a
      >
    {:else}
      <nav
        class="mx-auto flex flex-wrap items-center justify-between gap-x-3 text-zinc-700 *:py-2 *:hover:text-pink-700 max-md:order-last max-md:w-full md:gap-8 lg:gap-10 dark:text-zinc-300 dark:*:hover:text-pink-400"
        aria-label="Main"
      >
        <a href="#how-it-works">How it works</a>
        <a href="#wizard">CLI</a>
        <a href="#faq">FAQ</a>
        <a href={`${base}docs/`}>Docs</a>
      </nav>
    {/if}
    <div
      class="-mr-2 flex items-center gap-2 text-zinc-700 max-md:ml-auto md:gap-4 dark:text-zinc-300"
    >
      <a
        class="flex min-h-9 min-w-9 items-center justify-center gap-2 hover:text-pink-700 dark:hover:text-pink-400"
        href="https://github.com/4evy/pared"
        aria-label="GitHub repository"
      >
        <svg
          width="19"
          height="19"
          viewBox="0 0 24 24"
          fill="currentColor"
          aria-hidden="true"
        >
          <path d={siGithub.path} />
        </svg>
        <span class="max-md:hidden">GitHub</span>
      </a>
      <ModeToggle />
    </div>
  </div>
</header>
