<script lang="ts">
import Info from '@lucide/svelte/icons/info';
import { codeBlock, guideHeading, inlineCode, inlineLink } from '../ui';
import InstallCommands from './InstallCommands.svelte';
import ManualNav from './ManualNav.svelte';
import OptionsReference from './OptionsReference.svelte';
import SiteHeader from './SiteHeader.svelte';

const subheading =
  'mt-8 text-2xl font-semibold tracking-tight text-zinc-900 dark:text-zinc-50';

const base = import.meta.env.BASE_URL;

const example = `{
  imports = [ inputs.pared.darwinModules.default ];
  # For Home Manager, use inputs.pared.homeManagerModules.default instead

  programs.pared = {
    enable = true;
    defaultState = false;
    features.writingTools = true;
    features.spatialPhotos = null;
  };
}`;
</script>

<SiteHeader docs />
<div
  class="mx-auto lg:grid lg:w-9/10 lg:max-w-280 lg:grid-cols-[16rem_minmax(0,1fr)] lg:gap-[6vw]"
>
  <ManualNav />
  <main
    id="content"
    tabindex="-1"
    class="min-w-0 max-w-176 divide-y divide-zinc-200 pt-8 pb-30 leading-relaxed wrap-anywhere text-zinc-700 *:not-first:pt-12 *:not-last:pb-12 max-lg:mx-auto max-lg:w-9/10 lg:pt-11 dark:divide-zinc-800 dark:text-zinc-300 [&>section>p]:my-3.5 [&_strong]:font-semibold [&_strong]:text-zinc-900 dark:[&_strong]:text-zinc-50"
  >
    <section
      id="getting-started"
      aria-labelledby="getting-started-title"
      tabindex="-1"
    >
      <h1
        class="text-4xl font-semibold tracking-tighter text-zinc-900 sm:text-5xl dark:text-zinc-50"
        id="getting-started-title"
      >
        Getting started
      </h1>
      <p class="text-lg">
        Requires Apple silicon and macOS 27+. Opening the app or wizard
        changes nothing.
      </p>
      <h2 class={subheading} id="installation">Install Pared</h2>
      <InstallCommands includeApp />
      <p class="text-sm">
        <a
          class={inlineLink}
          href="https://github.com/4evy/pared#build-from-source"
          >Build from source</a
        >
        or
        <a
          class={inlineLink}
          href="https://github.com/4evy/pared/blob/master/docs/cli.md#install"
          >install the CLI offline</a
        >.
      </p>
      <div
        role="note"
        class="my-6 flex gap-3 rounded-xl bg-zinc-50 p-4 text-sm dark:bg-zinc-900"
      >
        <Info
          class="mt-1 shrink-0 text-pink-700 dark:text-pink-400"
          size={18}
          aria-hidden="true"
        />
        <p>
          Check model service access with
          <code class={inlineCode}>pared models check</code>
          before cleanup or downloads. Settings and local previews still work
          without service access.
        </p>
      </div>
      <h2 class={subheading} id="terminal-wizard">Terminal wizard</h2>
      <p>
        The installer opens the wizard. To reopen it, run
        <code class={inlineCode}>pared wizard</code> in a terminal at least
        40 columns wide and 16 rows tall. Choose <strong>Guided setup</strong>.
      </p>
      <p>
        Use <kbd>↑</kbd> and <kbd>↓</kbd> to move, <kbd>Space</kbd> to toggle
        features, and <kbd>Enter</kbd> to review the draft. Press <kbd>/</kbd>
        to search and <kbd>Esc</kbd> to clear the search. Selections persist
        across searches.
      </p>
    </section>
    <section
      id="feature-choices"
      aria-labelledby="feature-choices-title"
      tabindex="-1"
    >
      <h2 class={guideHeading} id="feature-choices-title">
        Features and profiles
      </h2>
      <p>
        Edit your policy in <strong>Features</strong>. New policies start
        with all features off.
      </p>
      <ul class="my-3 list-disc space-y-3 pl-6">
        <li>
          <strong>On</strong>
          allows the feature and keeps its models. It doesn’t download them.
        </li>
        <li>
          <strong>Off</strong>
          disables the feature where macOS allows it. Cleanup requires all
          known features that share a model to be off.
        </li>
        <li>
          <strong>App Default</strong>
          removes local overrides. Other policies still apply. Pared doesn’t
          restore previous values.
        </li>
      </ul>
      <p>
        To apply changes to profile controls, including App Default, save
        your choices, open <strong>Setup</strong>, and install the profile in
        System Settings. You can make several changes before installing it
        once. Until then, the old restrictions stay in effect.
      </p>
      <p>
        <a class={inlineLink} href="https://support.apple.com/en-us/105120"
          >Lockdown Mode</a
        >
        blocks manual profile installation. You can leave it on while editing
        settings or updating Pared. An update doesn’t replace the installed
        profile. If you choose to apply profile changes, turn off Lockdown
        Mode, install the updated profile, then turn Lockdown Mode back on.
      </p>
      <p>
        Some restrictions require supervised MDM enrollment. See
        <a
          class={inlineLink}
          href="https://github.com/4evy/pared/blob/master/docs/how-it-works.md#profile-compatibility"
          >profile compatibility</a
        >.
      </p>
      <p>
        Before updating macOS, replace profiles with legacy download redirects.
        If Software Update stalls, remove the old profile and retry.
      </p>
    </section>
    <section
      id="model-cleanup"
      aria-labelledby="model-cleanup-title"
      tabindex="-1"
    >
      <h2 class={guideHeading} id="model-cleanup-title">
        Remove or download models
      </h2>
      <p>
        Install the current profile. In <strong>Overview</strong> or
        <strong>Models</strong>, review and confirm removal. Saving a policy
        doesn’t remove models.
      </p>
      <p>
        Keeping Siri also keeps its shared foundation models. Apple’s asset
        service removes eligible models with SIP enabled.
      </p>
      <h3 class={subheading}>If models remain</h3>
      <p>
        Close affected apps, log out, or restart. Run
        <code class={inlineCode}>pared models status</code> before retrying.
        Removal can succeed even after a timeout.
      </p>
      <p>
        Pared checks folders, not free space. macOS may update storage totals
        later or download models again.
      </p>
      <h3 class={subheading}>Restore a feature</h3>
      <p>
        Turn the feature on, save, and replace the profile. Request models in
        <strong>Overview</strong> or <strong>Models</strong>. Downloads run in
        the background. If Pared can’t request a model, enable the feature in
        its Apple app.
      </p>
    </section>
    <section
      id="command-line"
      aria-labelledby="command-line-title"
      tabindex="-1"
    >
      <h2 class={guideHeading} id="command-line-title">Command line</h2>
      <p>
        Inspect settings and preview cleanup without changing anything:
      </p>
      <pre class={codeBlock}><code>pared features
pared status
pared models check
pared models cleanup --dry-run</code></pre>
      <p>
        Default policy:
        <code class={inlineCode}
          >~/Library/Application Support/pared/policy.json</code
        >. Use
        <code class={inlineCode}>--policy FILE</code>
        to select another policy.
      </p>
      <p>
        See the
        <a
          class={inlineLink}
          href="https://github.com/4evy/pared/blob/master/docs/cli.md"
          >CLI guide</a
        > or run <code class={inlineCode}>pared --help</code>.
      </p>
    </section>
    <section id="quick-start" aria-labelledby="quick-start-title" tabindex="-1">
      <h2 class={guideHeading} id="quick-start-title">Nix configuration</h2>
      <p>
        Add Pared to your flake:
      </p>
      <pre
        class={codeBlock}
      ><code>inputs.pared.url = "github:4evy/pared";</code></pre>
      <p>
        Pass <code class={inlineCode}>inputs</code> through
        <code class={inlineCode}>specialArgs</code>
        (nix-darwin) or
        <code class={inlineCode}>extraSpecialArgs</code>
        (Home Manager):
      </p>
      <pre class={codeBlock}><code>{example}</code></pre>
      <p>
        This enables Writing Tools (<code class={inlineCode}>true</code>) and
        leaves Spatial Photos unmanaged (<code class={inlineCode}>null</code>).
        Unlisted features inherit <code class={inlineCode}>defaultState</code>,
        which defaults to <code class={inlineCode}>false</code> (off).
        Unlike App Default, <code class={inlineCode}>null</code> leaves
        existing preferences intact.
      </p>
      <h3 class={subheading}>Rebuild and install the profile</h3>
      <p>
        For nix-darwin, set <code class={inlineCode}>system.primaryUser</code>
        first. Rebuild to apply preferences and generate the profile.
        Install <code class={inlineCode}>disable-apple-intelligence.mobileconfig</code>
        manually in System Settings. Find it in
        <code class={inlineCode}>/etc/pared</code> (nix-darwin) or
        <code class={inlineCode}>$XDG_CONFIG_HOME/pared</code>
        (Home Manager, usually <code class={inlineCode}>~/.config/pared</code>).
      </p>
      <p>
        The directory also contains <code class={inlineCode}>policy.json</code>
        and <code class={inlineCode}>declarations.json</code>. Only supervised
        MDM enrollment supports declarations.
      </p>
      <h3 class={subheading}>Model cleanup during activation</h3>
      <p>
        Both modules remove eligible models on activation, even before you
        install the profile. Set
        <code class={inlineCode}
          >programs.pared.cleanupOnActivation = false;</code
        >
        to opt out.
      </p>
      <p>
        After a successful cleanup, activation skips cleanup until the policy
        changes. Failed attempts retry on the next activation.
      </p>
      <p>
        Inspect the nix-darwin policy with
        <code class={inlineCode}
          >pared status --policy /etc/pared/policy.json</code
        >. For Home Manager, substitute its policy path. The app and CLI
        treat <code class={inlineCode}>/nix/store</code> as read-only.
        Edit the Nix configuration, rebuild, and replace the profile.
      </p>
      <a class={inlineLink} href={`${base}#how-it-works`}
        >Pared overview</a
      >
    </section>
    <OptionsReference />
  </main>
</div>
