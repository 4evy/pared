<script lang="ts">
import Check from '@lucide/svelte/icons/check';
import Copy from '@lucide/svelte/icons/copy';
import { onDestroy } from 'svelte';
import { homebrewCommand, installCommand, nixCommand } from '../install';
import { codeBlock, iconButton, inlineLink } from '../ui';
import Download from './Download.svelte';

let { includeApp = false }: { includeApp?: boolean } = $props();
const methods = ['macOS app', 'Terminal', 'Homebrew', 'Nix'] as const;
type Method = (typeof methods)[number];
const commands = {
  'macOS app': '',
  Terminal: installCommand,
  Homebrew: homebrewCommand,
  Nix: nixCommand,
};
let chosen = $state<Method>();
const method = $derived(chosen ?? (includeApp ? 'macOS app' : 'Terminal'));
const command = $derived(commands[method]);
let copyState = $state<'idle' | 'copied' | 'error'>('idle');
let resetTimer: ReturnType<typeof setTimeout> | undefined;

function selectMethod(name: Method) {
  chosen = name;
  copyState = 'idle';
}

async function copyCommand() {
  clearTimeout(resetTimer);
  const copiedCommand = command;
  try {
    await navigator.clipboard.writeText(copiedCommand);
    if (command !== copiedCommand) return;
    copyState = 'copied';
  } catch {
    if (command !== copiedCommand) return;
    copyState = 'error';
  }
  resetTimer = setTimeout(() => (copyState = 'idle'), 4000);
}
onDestroy(() => clearTimeout(resetTimer));
</script>

<div class={includeApp ? 'mt-2' : 'mt-4'}>
  <fieldset
    class="flex min-w-0 flex-wrap gap-x-3 border-b border-zinc-200 max-sm:justify-between sm:gap-x-6 dark:border-zinc-800"
  >
    <legend class="sr-only">Installation method</legend>
    {#each methods.slice(includeApp ? 0 : 1) as name}
      <label
        class="-mb-px border-b-2 border-transparent py-3 text-[0.8125rem] font-medium text-zinc-600 hover:text-zinc-900 has-checked:border-pink-600 has-checked:text-zinc-900 sm:text-sm dark:text-zinc-400 dark:hover:text-zinc-50 dark:has-checked:border-pink-400 dark:has-checked:text-zinc-50"
      >
        <input
          class="sr-only"
          type="radio"
          name="installation"
          value={name}
          checked={method === name}
          onchange={() => selectMethod(name)}
        >
        {name}
      </label>
    {/each}
  </fieldset>
  {#if method === 'macOS app'}
    <div class="mt-5 space-y-3">
      <Download compact />
      <p>Unzip Pared and move it to Applications.</p>
    </div>
  {:else}
    <div class={[codeBlock, 'flex items-start gap-3']}>
      <pre
        class="flex-1 wrap-anywhere whitespace-pre-wrap"
      ><code>{command}</code></pre>
      <button
        class={[iconButton, '-m-1.5 text-zinc-500 dark:text-zinc-400']}
        type="button"
        onclick={copyCommand}
        aria-label="Copy installation command"
        title="Copy installation command"
      >
        {#if copyState === 'copied'}
          <Check size={17} />
        {:else}
          <Copy size={17} />
        {/if}
      </button>
    </div>
    <p role="status" class={{ 'sr-only': copyState !== 'error' }}>
      {#if copyState === 'error'}
        Copy failed. Select and copy the command manually.
      {:else if copyState === 'copied'}
        Command copied.
      {/if}
    </p>
    <p class="mt-3 text-sm text-zinc-700 dark:text-zinc-300">
      {#if method === 'Terminal'}
        In the wizard, choose <strong>Install the Pared command</strong>
        to keep the CLI. No Xcode or Homebrew required.
      {:else if method === 'Homebrew'}
        Requires Xcode 27+. For setup, run <code>pared wizard</code>.
      {:else}
        Requires Nix flakes.
        <a
          class={inlineLink}
          href={`${import.meta.env.BASE_URL}docs/#quick-start`}
          >Configure the Nix module</a
        >
      {/if}
    </p>
  {/if}
</div>
