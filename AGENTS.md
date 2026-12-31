# Mobile agent guidance

Release targets are `apps/guardian` and `apps/teacher` on Android and iOS. Preserve the existing Android store IDs and signing aliases. Before UI work, read the app's own `README.md`, which defines its structure and design. Use `docs/specs/design-language-spec.md` and `docs/specs/shared-components-spec.md` for brand, tokens and shared components. Read `spec/levit/AGENTS.md` before Levit changes. Current source defines behavior; historical proposals do not authorize features.

Use generated EDAYA 1.0.0 tokens, bundled Poppins/Inter, supplied logo assets, and existing shared/feature widgets. Preserve controllers, routes, grants, data, validation and action outcomes. The app READMEs and the specs not marked as archived are normative; human reference material and implementation trackers remain separate. Update specs, component registry and current examples with design changes. Run `melos run verify` and relevant isolated integration journeys. Do not restore old gallery packs or font dependencies. The apps used before are described in `docs/archived-apps.md`; do not copy their design or code back without a request.

## Agent skills

In the EDAYA workspace, read `../AGENTS.md` for the shared tracker, triage labels, glossary and multi-repository workflow. In a linked worktree use the coordinator's workspace path instead. If working from a standalone clone, use the supplied ticket and request the shared context when needed.
