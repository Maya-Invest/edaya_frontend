# Mobile agent guidance

Release targets are `apps/guardian` and `apps/teacher` on Android and iOS. Preserve the existing Android store IDs and signing aliases. Read `docs/specs/design-language-spec.md` and `docs/specs/shared-components-spec.md` before UI work and `spec/levit/AGENTS.md` before Levit changes. Current source defines behavior; historical proposals do not authorize features.

Use generated EDAYA 1.0.0 tokens, bundled Poppins/Inter, supplied logo assets, and existing shared/feature widgets. Preserve controllers, routes, grants, data, validation and action outcomes. UI specifications are normative; human reference material and implementation trackers remain separate. Update specs, component registry and current examples with design changes. Run `melos run verify` and relevant isolated integration journeys. Do not restore old gallery packs or font dependencies.

## Impeccable

For `$impeccable` tasks, run the skill's context command from the repository root with `--target` and the relevant app path or Dart file. Use `apps/guardian` or `apps/teacher` for adaptive iOS and Android guidance and `apps/admin` for Flutter Web. Each app has its own `PRODUCT.md`. If the target is unclear, ask which app to review. Check rendered Flutter screens alongside the Dart source.

## Superdesign

For `$superdesign`, run the CLI with its own Node installation when available. Use `PATH="$(dirname "$(command -v superdesign)"):$PATH" superdesign --version` and the same PATH prefix for subsequent commands. This keeps other Node installations from taking precedence for this CLI.
