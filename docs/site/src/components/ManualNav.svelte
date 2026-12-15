<script lang="ts">
import BookOpen from '@lucide/svelte/icons/book-open';
import Box from '@lucide/svelte/icons/box';
import ChevronDown from '@lucide/svelte/icons/chevron-down';
import FileSliders from '@lucide/svelte/icons/file-sliders';
import HardDrive from '@lucide/svelte/icons/hard-drive';
import List from '@lucide/svelte/icons/list';
import Search from '@lucide/svelte/icons/search';
import SlidersHorizontal from '@lucide/svelte/icons/sliders-horizontal';
import Terminal from '@lucide/svelte/icons/terminal';
import X from '@lucide/svelte/icons/x';
import { innerWidth, scrollY } from 'svelte/reactivity/window';
import { revision } from '../content';
import { releasesPage } from '../install';
import { iconButton } from '../ui';

const groupHeading =
  'mt-5 mb-2 px-2.5 font-semibold text-zinc-900 dark:text-zinc-50';
const navLink =
  'my-0.5 flex items-center gap-2.5 rounded-lg px-2.5 py-2.5 hover:bg-zinc-100 dark:hover:bg-zinc-900';

const sectionLink = [
  navLink,
  'aria-[current=location]:bg-pink-50 aria-[current=location]:font-medium aria-[current=location]:text-pink-700 dark:aria-[current=location]:bg-pink-950/60 dark:aria-[current=location]:text-pink-300',
];

const guides = [
  { id: 'getting-started', label: 'Getting started', icon: BookOpen },
  {
    id: 'feature-choices',
    label: 'Features and profiles',
    icon: SlidersHorizontal,
  },
  { id: 'model-cleanup', label: 'Model management', icon: HardDrive },
];
const reference = [
  { id: 'command-line', label: 'Command line', icon: Terminal },
  { id: 'quick-start', label: 'Nix configuration', icon: Box },
  { id: 'sec-options', label: 'Nix options', icon: FileSliders },
];
const groups = [
  { label: 'Guide', items: guides },
  { label: 'Reference', items: reference },
];
const sections = [...guides, ...reference];
const reversed = [...sections].reverse();
let expanded = $state(false);
let sidebar: HTMLElement;
let menuButton: HTMLButtonElement;
let dialog: HTMLDialogElement;
let search: HTMLInputElement;
let query = $state('');
const active = $derived.by(() => {
  if (scrollY.current === undefined) return sections[0];
  const offset = (innerWidth.current ?? 0) >= 1024 ? 120 : 160;
  return (
    reversed.find(
      ({ id }) =>
        (document.getElementById(id)?.getBoundingClientRect().top ??
          Infinity) <= offset,
    ) ?? sections[0]
  );
});

type Result = { id: string; label: string; text: string };
let topics = $state<Result[]>([]);
const term = $derived(query.trim().toLowerCase());
const matches = $derived(
  topics
    .filter(
      ({ label, text }) =>
        label.toLowerCase().includes(term) || text.toLowerCase().includes(term),
    )
    .map(({ id, label, text }) => ({ id, label, snippet: excerpt(text) })),
);

function excerpt(text: string) {
  const index = text.toLowerCase().indexOf(term);
  if (!term || index < 0) return;
  const end = index + term.length;
  return {
    before:
      (index > 42 ? '…' : '') + text.slice(Math.max(0, index - 42), index),
    hit: text.slice(index, end),
    after: text.slice(end, end + 55) + (text.length > end + 55 ? '…' : ''),
  };
}

function openSearch() {
  if (dialog.open) {
    search.select();
    return;
  }
  if (expanded) menuButton.focus();
  query = '';
  expanded = false;
  topics = sections
    .filter(({ id }) => id !== 'sec-options')
    .map(({ id, label }) => ({
      id,
      label,
      text: document.getElementById(id)?.innerText.replace(/\s+/g, ' ') ?? '',
    }));
  dialog.showModal();
  search.focus();
}

function openFirst(event: KeyboardEvent) {
  if (event.key !== 'Enter' || event.isComposing || !matches.length) return;
  event.preventDefault();
  dialog.querySelector('a')?.click();
}

function dismissMenu(event: Event) {
  if (expanded && !event.composedPath().includes(sidebar)) expanded = false;
}

function shortcut(event: KeyboardEvent) {
  if (event.key === 'Escape' && expanded) {
    expanded = false;
    menuButton.focus();
  }
  if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k') {
    event.preventDefault();
    openSearch();
  }
}
</script>

<svelte:window
  onkeydown={shortcut}
  onfocusin={dismissMenu}
  onpointerdown={dismissMenu}
/>
<aside
  bind:this={sidebar}
  aria-label="Documentation"
  class="sticky top-16 z-20 border-zinc-200 bg-white text-sm text-zinc-700 max-lg:flex max-lg:h-13 max-lg:items-center max-lg:justify-between max-lg:border-b max-lg:px-[5%] lg:top-18 lg:h-[calc(100dvh-4.5rem)] lg:overflow-y-auto lg:border-r lg:pt-8 lg:pr-6 lg:pb-4 lg:pl-1 dark:bg-zinc-950 dark:text-zinc-300 dark:border-zinc-800"
>
  <button
    bind:this={menuButton}
    type="button"
    class="peer group flex min-h-10 items-center gap-2 font-medium lg:hidden"
    aria-label={`${active.label}, documentation sections`}
    aria-expanded={expanded}
    aria-controls="sections"
    onclick={() => (expanded = !expanded)}
  >
    <List size={17} />{active.label}<ChevronDown
      class="group-aria-expanded:rotate-180"
      size={16}
    />
  </button>
  <button
    type="button"
    class="flex items-center gap-2 rounded-lg p-2.5 text-zinc-600 hover:bg-zinc-100 max-lg:-mr-2 lg:w-full lg:border lg:border-zinc-200 dark:text-zinc-400 dark:hover:bg-zinc-900 dark:lg:border-zinc-800"
    aria-haspopup="dialog"
    aria-keyshortcuts="Meta+k Control+k"
    onclick={openSearch}
  >
    <Search size={16} />
    <span class="max-sm:sr-only">Search guides</span>
    <kbd class="ml-auto font-sans text-xs max-lg:hidden">⌘ K</kbd>
  </button>
  <nav
    aria-label="Documentation sections"
    class="border-zinc-200 bg-white pb-4 max-lg:absolute max-lg:inset-x-0 max-lg:top-full max-lg:max-h-[calc(100dvh-7.25rem)] max-lg:overflow-y-auto max-lg:border-b max-lg:px-[5%] max-lg:shadow-lg max-lg:peer-aria-[expanded=false]:hidden dark:border-zinc-800 dark:bg-zinc-950"
    id="sections"
  >
    {#each groups as group}
      <h2 class={groupHeading}>{group.label}</h2>
      {#each group.items as item}
        <a
          class={sectionLink}
          href={`#${item.id}`}
          aria-current={active === item ? 'location' : undefined}
          onclick={() => (expanded = false)}
        >
          <item.icon size={17} />{item.label}
        </a>
      {/each}
    {/each}
    <h2 class={groupHeading}>Project</h2>
    <a class={navLink} href={releasesPage}>Releases</a>
    <a
      class={navLink}
      href={`https://github.com/4evy/pared/commit/${revision}`}
    >
      Revision <code class="text-xs">{revision.slice(0, 8)}</code>
    </a>
  </nav>
</aside>

<dialog
  bind:this={dialog}
  class="mx-auto mt-[10dvh] max-h-[85dvh] w-[92vw] max-w-lg rounded-2xl border border-zinc-200 bg-white p-2.5 text-zinc-900 shadow-2xl backdrop:bg-black/50 dark:border-zinc-800 dark:bg-zinc-950 dark:text-zinc-50"
  aria-label="Search guides"
>
  <search
    aria-label="Guides"
    class="mb-2 flex items-center gap-2.5 border-b border-zinc-200 pb-2 pl-2.5 focus-within:border-pink-600 dark:border-zinc-800 dark:focus-within:border-pink-400"
  >
    <Search size={18} />
    <input
      class="min-w-0 flex-1 placeholder:text-zinc-600 dark:placeholder:text-zinc-400"
      type="search"
      bind:this={search}
      bind:value={query}
      placeholder="Search guides"
      aria-label="Search guides"
      onkeydown={openFirst}
    >
    <button
      class={iconButton}
      type="button"
      aria-label="Close search"
      onclick={() => dialog.close()}
    >
      <X size={18} />
    </button>
  </search>
  <p role="status" class={matches.length ? 'sr-only' : 'p-2.5'}>
    {#if !matches.length}
      No matching guides
    {:else if term}
      {matches.length}
      matching {matches.length === 1 ? 'guide' : 'guides'}. Press Enter to open
      {matches[0].label}.
    {/if}
  </p>
  {#each matches as match}
    <a
      class="block rounded-lg p-2.5 hover:bg-zinc-100 dark:hover:bg-zinc-900"
      href={`#${match.id}`}
      onclick={() => dialog.close()}
    >
      {match.label}
      {#if match.snippet}
        <small class="mt-1 block wrap-anywhere text-zinc-600 dark:text-zinc-400"
          >{match.snippet.before}<mark
            class="bg-pink-100 text-pink-700 dark:bg-pink-950 dark:text-pink-300"
            >{match.snippet.hit}</mark
          >{match.snippet.after}</small
        >
      {/if}
    </a>
  {/each}
  <a
    class="block rounded-lg p-2.5 text-sm wrap-anywhere text-pink-700 hover:bg-zinc-100 dark:text-pink-400 dark:hover:bg-zinc-900"
    href={term ? `?q=${encodeURIComponent(query.trim())}#sec-options` : '#sec-options'}
    onclick={() => dialog.close()}
  >
    Search Nix options{term ? ` for “${query.trim()}”` : ''}
  </a>
</dialog>
