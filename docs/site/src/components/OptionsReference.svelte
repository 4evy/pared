<script lang="ts">
import Search from '@lucide/svelte/icons/search';
import X from '@lucide/svelte/icons/x';
import { resource, useEventListener, watch } from 'runed';
import { tick } from 'svelte';
import { loadOptions } from '../options';
import { guideHeading, iconButton, textLink } from '../ui';
import OptionDefinition from './OptionDefinition.svelte';

const optionsResource = resource(
  () => true,
  (_, __, { signal }) => loadOptions(signal),
);
const options = $derived(optionsResource.current ?? []);
let search = $state<HTMLInputElement>();
let query = $state(new URLSearchParams(window.location.search).get('q') ?? '');
let opened = $state<Record<string, boolean>>({});
const matches = $derived(
  options.filter((option) =>
    option.searchText.includes(query.trim().toLowerCase()),
  ),
);
const resultCount = $derived(
  query.trim()
    ? `${matches.length} of ${options.length} options`
    : `${options.length} options available`,
);

function clearSearch() {
  query = '';
  search?.focus();
}

function expandResults() {
  opened = Object.fromEntries(matches.map(({ name }) => [name, true]));
}

$effect(() => {
  const url = new URL(window.location.href);
  if (query) url.searchParams.set('q', query);
  else url.searchParams.delete('q');
  window.history.replaceState(window.history.state, '', url);
});
async function revealHash() {
  let name: string;
  try {
    name = decodeURIComponent(window.location.hash.slice(5));
  } catch {
    return;
  }
  if (!window.location.hash.startsWith('#opt-')) return;
  const option = options.find((option) => option.name === name);
  if (!option) return;
  if (!option.searchText.includes(query.trim().toLowerCase())) query = '';
  opened = { ...opened, [name]: true };
  await tick();
  const target = document.getElementById(`opt-${name}`);
  target?.querySelector('summary')?.focus({ preventScroll: true });
  target?.scrollIntoView();
}
watch(
  () => optionsResource.loading,
  (loading) => {
    if (!loading && !optionsResource.error) void revealHash();
  },
);
useEventListener(
  () => window,
  'hashchange',
  () => void revealHash(),
);
useEventListener(
  () => window,
  'popstate',
  () => {
    query = new URLSearchParams(window.location.search).get('q') ?? '';
    void revealHash();
  },
);
</script>
<section
  class="min-h-[calc(100dvh-8.5rem)] lg:min-h-[calc(100dvh-6.5rem)]"
  id="sec-options"
  tabindex="-1"
  aria-labelledby="options-title"
>
  <h2 class={guideHeading} id="options-title">Nix option reference</h2>
  {#if optionsResource.error}
    <p role="alert">{optionsResource.error.message}</p>
    <button
      class={textLink}
      type="button"
      onclick={() => void optionsResource.refetch()}
    >
      Retry
    </button>
  {:else if optionsResource.loading}
    <p role="status">Loading options…</p>
  {:else}
    <search class="mt-5 block" aria-label="Configuration options">
      <label class="font-medium" for="option-search"
        >Search options</label
      >
      <div
        class="mt-1.5 mb-3 flex items-center gap-2.5 rounded-lg border border-zinc-500 px-3 py-2 focus-within:border-pink-600 dark:border-zinc-400 dark:focus-within:border-pink-400"
      >
        <Search size={18} />
        <input
          class="min-w-0 flex-1 placeholder:text-zinc-600 dark:placeholder:text-zinc-400 [&::-webkit-search-cancel-button]:hidden"
          bind:this={search}
          id="option-search"
          type="search"
          bind:value={query}
          placeholder="Name, description, or type"
          autocomplete="off"
        >
        {#if query}
          <button
            type="button"
            class={[iconButton, '-my-1.5 -mr-2']}
            aria-label="Clear option search"
            title="Clear search"
            onclick={clearSearch}
          >
            <X size={16} />
          </button>
        {/if}
      </div>
    </search>
    <div
      class="mb-5 flex flex-wrap items-center gap-x-4 gap-y-1.5 text-sm text-pink-700 *:not-first:hover:underline dark:text-pink-400"
    >
      <p class="mr-auto text-zinc-700 dark:text-zinc-300" role="status">
        {matches.length ? resultCount : 'No options match this search.'}
      </p>
      {#if matches.length}
        <button class="py-2" type="button" onclick={expandResults}>
          Expand results
        </button>
        <button class="py-2" type="button" onclick={() => (opened = {})}>
          Collapse all
        </button>
      {/if}
    </div>
    {#if matches.length}
      <h3 class="sr-only">Option definitions</h3>
      <ul
        class="divide-y divide-zinc-200 border-y border-zinc-200 dark:divide-zinc-800 dark:border-zinc-800"
      >
        {#each matches as option (option.name)}
          <OptionDefinition
            {option}
            open={opened[option.name] ?? false}
            onToggle={(open) => (opened = { ...opened, [option.name]: open })}
          />
        {/each}
      </ul>
    {/if}
  {/if}
</section>
