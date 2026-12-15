<script lang="ts">
import ChevronRight from '@lucide/svelte/icons/chevron-right';
import Link from '@lucide/svelte/icons/link';
import { stringifyDocValue } from '../options';
import type { OptionEntry } from '../types';
import { inlineCode, inlineLink, textLink } from '../ui';

let {
  option,
  onToggle,
  open = false,
}: {
  onToggle: (open: boolean) => void;
  open?: boolean;
  option: OptionEntry;
} = $props();

const optionId = $derived(`opt-${option.name}`);
</script>

<li>
  <details
    id={optionId}
    class="group target:bg-pink-50 dark:target:bg-pink-950/60"
    {open}
    ontoggle={(event) => onToggle(event.currentTarget.open)}
  >
    <summary
      class="grid grid-cols-[auto_1fr] items-baseline gap-x-2.5 gap-y-1 px-1.5 py-4 hover:bg-zinc-100 sm:grid-cols-[auto_minmax(0,1fr)_minmax(auto,30%)] dark:hover:bg-zinc-900 [&::-webkit-details-marker]:hidden"
    >
      <ChevronRight class="mt-1 self-start group-open:rotate-90" size={16} />
      <code class="text-[0.9375rem] font-medium text-zinc-900 dark:text-zinc-50"
        >{option.name}</code
      >
      {#if option.type}
        <span
          class="text-right text-sm text-zinc-600 max-sm:hidden dark:text-zinc-400"
          >{option.type}</span
        >
      {/if}
      {#if !open}
        <span
          class="col-start-2 -col-end-1 line-clamp-2 text-sm"
          aria-hidden="true"
        >
          {stringifyDocValue(option.description)}
        </span>
      {/if}
    </summary>
    <div class="pr-4 pb-5 pl-8 text-[0.9375rem]">
      <p>{stringifyDocValue(option.description)}</p>
      <dl
        class="my-4 grid gap-x-6 gap-y-2 sm:grid-cols-[auto_1fr] [&_dt]:text-zinc-600 dark:[&_dt]:text-zinc-400"
      >
        {#if option.type}
          <dt>Type</dt>
          <dd>{option.type}</dd>
        {/if}
        {#if option.default != null}
          <dt>Default</dt>
          <dd>
            <code class={inlineCode}>{stringifyDocValue(option.default)}</code>
          </dd>
        {/if}
        {#if option.example != null}
          <dt>Example</dt>
          <dd>
            <code class={inlineCode}>{stringifyDocValue(option.example)}</code>
          </dd>
        {/if}
        {#if option.declarations?.length}
          <dt>Declared by</dt>
          <dd>
            {#each option.declarations as declaration}
              <a class={inlineLink} href={declaration.url}>
                <code>{declaration.name}</code>
              </a>
            {/each}
          </dd>
        {/if}
      </dl>
      <a class={textLink} href={`#${optionId}`}>
        <Link size={14} />Permalink
        <span class="sr-only">{option.name}</span>
      </a>
    </div>
  </details>
</li>
