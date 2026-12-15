<script lang="ts">
import { ModeWatcher } from 'mode-watcher';
import Documentation from './components/Documentation.svelte';
import LandingPage from './components/LandingPage.svelte';

let { page }: { page: 'home' | 'docs' } = $props();
</script>

<ModeWatcher
  defaultMode="system"
  themeColors={{ light: '#ffffff', dark: '#09090b' }}
/>
<div class="min-h-screen selection:bg-pink-200 selection:text-pink-950">
  <a
    class="fixed start-4 top-3 z-50 rounded-lg bg-white px-5 py-3 shadow-md not-focus:sr-only dark:bg-zinc-950"
    href="#content"
    >Skip to main content</a
  >
  {#if page === 'docs'}
    <Documentation />
  {:else}
    <LandingPage />
  {/if}
</div>
