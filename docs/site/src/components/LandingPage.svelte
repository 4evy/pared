<script lang="ts">
import ArrowRight from '@lucide/svelte/icons/arrow-right';
import Terminal from '@lucide/svelte/icons/terminal';
import X from '@lucide/svelte/icons/x';
import ZoomIn from '@lucide/svelte/icons/zoom-in';
import { mode } from 'mode-watcher';
import { releasesPage } from '../install';
import { iconButton, inlineLink, textLink } from '../ui';
import Brand from './Brand.svelte';
import Download from './Download.svelte';
import InstallCommands from './InstallCommands.svelte';
import Question from './Question.svelte';
import SiteHeader from './SiteHeader.svelte';

const split =
  'mx-auto grid w-9/10 max-w-270 gap-8 border-t border-zinc-200 py-14 md:grid-cols-[minmax(0,4fr)_minmax(0,5fr)] md:gap-12 md:py-20 lg:gap-20 lg:py-24 dark:border-zinc-800';
const heading =
  'text-[clamp(2rem,3.2vw,2.75rem)]/tight font-[650] tracking-tight';

const base = import.meta.env.BASE_URL;
const docs = `${base}docs/`;
const screens = [
  {
    title: 'Features',
    image: 'app-features',
    alt: 'Draft policy with Writing Tools off',
    description:
      'New policies start with all features off. Set each to On, Off, or App Default.',
  },
  {
    title: 'Setup',
    image: 'app-setup',
    alt: 'Profile status and installation steps',
    description:
      'After each save, install the updated profile in System Settings.',
  },
  {
    title: 'Overview',
    image: 'app-overview',
    alt: 'Feature summary and model controls',
    description:
      'Review models before removal. Features set to On or App Default keep their shared models.',
  },
];
let selected = $state.raw(screens[0]);
const screenshot = $derived(
  `${base}images/${selected.image}${mode.current === 'dark' ? '-dark' : ''}.webp`,
);
let screenshotDialog: HTMLDialogElement;
</script>

<div class="overflow-clip">
  <SiteHeader />
  <main id="content" tabindex="-1">
    <section
      class="pt-8 text-center md:pt-[clamp(3.5rem,6vw,6rem)]"
      aria-labelledby="hero-title"
    >
      <div class="relative z-10 px-4" id="install">
        <h1
          id="hero-title"
          class="text-[clamp(2rem,10vw,4rem)]/none font-[650] tracking-tighter text-balance md:text-[min(5.65vw,5.5rem)]"
        >
          Manage <span class="max-md:block">Apple Intelligence</span>
        </h1>
        <p
          class="mx-auto mt-5 max-w-xl text-[clamp(1.125rem,1.5vw,1.3125rem)] text-balance text-zinc-700 dark:text-zinc-300"
        >
          Turn features on or off individually. Remove unused models from your
          Mac.
        </p>
        <div
          class="mx-auto mt-8 mb-3.5 flex justify-center gap-3 max-sm:max-w-64 max-sm:flex-col"
        >
          <Download />
          <a
            class="inline-flex h-12 items-center justify-center gap-2 rounded-xl border border-zinc-200 bg-zinc-100 px-5 font-semibold tracking-tight hover:bg-zinc-200 motion-safe:transition-colors dark:border-zinc-800 dark:bg-zinc-900 dark:hover:bg-zinc-800"
            href="#wizard"
          >
            <Terminal size={19} />
            Install via Terminal
          </a>
        </div>
        <p
          class="text-xs text-zinc-600 sm:text-[0.8125rem] sm:*:mx-1 dark:text-zinc-400"
        >
          Apple silicon <span>·</span> macOS 27+ <span>·</span>
          Free and open source
        </p>
      </div>
      <figure class="mt-8 scroll-mt-2" id="how-it-works" tabindex="-1">
        <div class="relative isolate">
          <div
            aria-hidden="true"
            class="pointer-events-none absolute -inset-x-1/6 -top-1/5 -bottom-[4%] -z-10 -skew-y-6 mask-linear-[transparent,black_44%,transparent_98%] mask-radial-[48%_36%_at_top,transparent_72%,black] md:-inset-x-1/10 md:mask-radial-[42%_31%_at_top,transparent_58%,black]"
          >
            <div
              class="size-full bg-linear-100 from-rose-400 via-pink-700 to-pink-500 mask-[repeating-radial-gradient(ellipse_66%_95%_at_50%_112%,black_0_1.5px,transparent_2px_8px)]"
            ></div>
          </div>
          <button
            type="button"
            class="group relative mx-auto block w-[96%] max-w-260 cursor-zoom-in drop-shadow-2xl md:w-[78%]"
            onclick={() => screenshotDialog.showModal()}
            aria-haspopup="dialog"
            aria-label={`Enlarge ${selected.title} screenshot`}
          >
            <img
              src={screenshot}
              width="1232"
              height="872"
              fetchpriority="high"
              alt={selected.alt}
            >
            <span
              class="absolute right-[6%] bottom-[11%] rounded-full bg-black/70 p-2.5 text-white opacity-0 group-hover:opacity-100 group-focus-visible:opacity-100"
              ><ZoomIn size={18} /></span
            >
          </button>
        </div>
        <figcaption class="mb-14 max-md:mt-5 md:mb-22">
          <fieldset
            class="mx-auto inline-flex max-w-[95%] min-w-0 flex-wrap justify-center rounded-xl border border-zinc-200 bg-zinc-100 p-1 dark:border-zinc-800 dark:bg-zinc-900"
          >
            <legend class="sr-only">App screenshots</legend>
            {#each screens as screen}
              <label
                class="rounded-lg px-3 py-1.5 text-sm font-medium text-zinc-600 hover:text-zinc-900 has-checked:bg-white has-checked:text-zinc-900 has-checked:shadow-sm sm:px-5 dark:text-zinc-400 dark:hover:text-zinc-50 dark:has-checked:bg-zinc-800 dark:has-checked:text-zinc-50"
              >
                <input
                  type="radio"
                  class="sr-only"
                  name="screenshot"
                  value={screen}
                  bind:group={selected}
                >
                {screen.title}
              </label>
            {/each}
          </fieldset>
          <p
            class="mx-auto mt-5 mb-3 min-h-12 w-9/10 max-w-xl text-balance text-zinc-700 dark:text-zinc-300"
            aria-live="polite"
          >
            {selected.description}
          </p>
          <a class={textLink} href={docs}
            >Setup guide <ArrowRight size={16} /></a
          >
        </figcaption>
      </figure>
    </section>

    <section
      id="wizard"
      class={split}
      aria-labelledby="wizard-title"
      tabindex="-1"
    >
      <div>
        <h2 class={heading} id="wizard-title">Terminal wizard</h2>
        <p class="mt-4 text-[1.0625rem] text-zinc-700 dark:text-zinc-300">
          Configure features, install the profile, and review model removal with
          <code>pared wizard</code>.
        </p>
        <InstallCommands />
        <a class={[textLink, 'mt-6']} href={`${docs}#command-line`}>
          Command-line guide <ArrowRight size={16} />
        </a>
      </div>
      <figure class="self-center">
        <video
          class="rounded-2xl border border-zinc-200 shadow-xl dark:border-zinc-800"
          controls
          preload="none"
          poster={`${base}images/wizard.webp`}
          width="1080"
          height="780"
          aria-label="Pared terminal wizard walkthrough"
        >
          <source src={`${base}images/wizard.webm`} type="video/webm">
          <track
            kind="captions"
            src={`${base}images/wizard.vtt`}
            srclang="en"
            label="English"
            default
          >
          <a href={`${base}images/wizard.webp`}>View the wizard screenshot</a>
        </video>
        <figcaption class="mt-3 text-sm text-zinc-700 dark:text-zinc-300">
          <details>
            <summary class="py-2 font-medium">Transcript</summary>
            <p>
              Run <code>pared wizard</code>. Search for and select Genmoji and
              Writing Tools. Review and discard the draft. Preview eligible
              model sets and decline removal. Nothing changes.
            </p>
          </details>
        </figcaption>
      </figure>
    </section>

    <section id="faq" class={split} aria-labelledby="faq-title" tabindex="-1">
      <div>
        <h2 class={heading} id="faq-title">Common questions</h2>
        <a class={[textLink, 'mt-6']} href={`${docs}#model-cleanup`}>
          Model removal guide <ArrowRight size={16} />
        </a>
      </div>
      <div class="divide-y divide-zinc-200 dark:divide-zinc-800">
        <Question title="Can I keep Siri or Writing Tools?">
          Yes. Set either feature to On or App Default to keep its models,
          including shared foundation models.
        </Question>
        <Question title="Does saving settings remove models?">
          No. The app and wizard ask you to confirm removal separately. Both
          <a class={inlineLink} href={`${docs}#quick-start`}>Nix modules</a>
          remove eligible models during activation by default.
        </Question>
        <Question title="How much storage can I recover?">
          It depends on which installed models other features still need. Pared
          checks folders, not bytes freed. System Settings may take time to
          update the storage total.
        </Question>
        <Question title="Why are some models still installed?">
          Apps can hold models open. Close those apps, log out, or restart.
          Check <code>pared models status</code> before retrying. To check
          service access without changing models, run
          <code>pared models check</code>.
        </Question>
        <Question title="Do I need to disable SIP?">
          No. Apple’s asset service removes models with System Integrity
          Protection enabled.
        </Question>
        <Question title="Which settings work on a personal Mac?">
          Local preferences and supported profile controls work without MDM.
          Some restrictions require supervision. macOS can download models again
          during updates.
        </Question>
      </div>
    </section>
  </main>

  <footer
    class="mx-auto flex w-9/10 max-w-270 items-center justify-between gap-5 border-t border-zinc-200 py-8 max-md:flex-col dark:border-zinc-800"
  >
    <Brand small />
    <nav
      class="flex flex-wrap justify-center gap-x-5 gap-y-3 text-sm text-zinc-700 *:hover:text-pink-700 dark:text-zinc-300 dark:*:hover:text-pink-400"
      aria-label="Footer"
    >
      <a href={docs}>Documentation</a>
      <a href={releasesPage}>Releases</a>
      <a href="https://github.com/4evy/pared">Source</a>
      <a href={`${base}LICENSE`}>MIT license</a>
    </nav>
  </footer>

  <dialog
    bind:this={screenshotDialog}
    class="m-auto max-h-[94dvh] w-[98vw] max-w-308 overscroll-contain bg-transparent backdrop:bg-black/85"
    aria-label={`Pared ${selected.title}`}
  >
    <button
      class={[
  iconButton,
  'fixed top-4 right-4 bg-white text-zinc-900 dark:bg-zinc-900 dark:text-zinc-50',
]}
      type="button"
      aria-label="Close screenshot"
      onclick={() => screenshotDialog.close()}
    >
      <X size={20} />
    </button>
    <img
      class="min-w-232"
      src={screenshot}
      width="1232"
      height="872"
      alt={selected.alt}
    >
  </dialog>
</div>
