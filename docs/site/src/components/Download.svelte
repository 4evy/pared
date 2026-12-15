<script lang="ts">
import { siApple } from 'simple-icons';
import { appDownload } from '../install';

let { compact = false }: { compact?: boolean } = $props();
</script>

<a
  class="inline-flex items-center justify-center gap-2 rounded-xl bg-zinc-900 font-semibold tracking-tight text-white hover:bg-pink-700 motion-safe:transition-colors dark:bg-zinc-50 dark:text-zinc-950 dark:hover:bg-pink-400 {compact ? 'h-11 px-4 text-sm' : 'h-12 px-5'}"
  href={appDownload}
>
  <svg
    width="19"
    height="19"
    viewBox="0 0 24 24"
    fill="currentColor"
    aria-hidden="true"
  >
    <path d={siApple.path} />
  </svg>
  Download for macOS
</a>
