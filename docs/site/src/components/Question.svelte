<script lang="ts">
import ChevronDown from '@lucide/svelte/icons/chevron-down';
import type { Snippet } from 'svelte';

let { title, children }: { title: string; children: Snippet } = $props();
</script>

<details class="group">
  <summary
    class="flex items-center justify-between gap-4 py-4.5 text-[1.0625rem] font-medium tracking-tight [&::-webkit-details-marker]:hidden"
  >
    {title}
    <ChevronDown
      size={18}
      class="shrink-0 text-zinc-500 group-open:rotate-180 dark:text-zinc-400"
    />
  </summary>
  <p class="mr-6 pb-5 text-zinc-700 dark:text-zinc-300">
    {@render children()}
  </p>
</details>
