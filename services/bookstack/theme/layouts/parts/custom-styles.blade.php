{{--
    Unkn.In theme: replaces BookStack's colour block.
    Primary and link colours are fixed to the Unkn.In palette (same as the
    Authentik brand CSS), so the matching fields under Settings → Customization
    no longer have any effect. Shelf/book/chapter/page colours still come from
    those settings.
--}}
<style>
    :root {
        --color-primary: #d24848;
        --color-primary-light: rgba(210, 72, 72, 0.12);
        --color-link: #b33a3a;
        --color-bookshelf: {{ setting('bookshelf-color') }};
        --color-book: {{ setting('book-color') }};
        --color-chapter: {{ setting('chapter-color') }};
        --color-page: {{ setting('page-color') }};
        --color-page-draft: {{ setting('page-draft-color') }};
    }
    :root.dark-mode {
        --color-primary: #d24848;
        --color-primary-light: rgba(210, 72, 72, 0.18);
        --color-link: #ec7b7b;
        --color-bookshelf: {{ setting('bookshelf-color-dark') }};
        --color-book: {{ setting('book-color-dark') }};
        --color-chapter: {{ setting('chapter-color-dark') }};
        --color-page: {{ setting('page-color-dark') }};
        --color-page-draft: {{ setting('page-draft-color-dark') }};
    }
</style>
{{-- ?v= changes whenever unknin.css changes, so browsers don't keep a stale copy (the file is cached for a day). --}}
<link rel="stylesheet" href="{{ url('/theme/unknin/unknin.css') }}?v=@cssVersion@">
