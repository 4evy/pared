<script lang="ts">
let { small = false }: { small?: boolean } = $props();
const base = import.meta.env.BASE_URL;
</script>

<a
  class="inline-flex items-center gap-1.5 text-xl font-bold tracking-tighter {small ? '' : 'md:text-2xl'}"
  href={base}
  aria-label="Pared home"
>
  <img
    class={small ? 'size-7' : 'size-8 md:size-9'}
    src={`${base}images/mark.svg`}
    width="36"
    height="36"
    alt=""
  >
  Pared
</a>
