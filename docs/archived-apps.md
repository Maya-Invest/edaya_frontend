# Archived Flutter apps

Admin, Staff, Guardian and Teacher were rewritten and took the place of the earlier Flutter versions. The earlier ones are kept in Git, not in the working tree.

The tag `archive/flutter-apps-v1` holds all four as they last were, with what only they used: `packages/edaya_web_design`, the vendored Syncfusion packages in `external_packages`, the Admin design pack and the Staff route tracker.

## Look at one

```bash
git show archive/flutter-apps-v1:apps/staff/README.md
```

To run it, check the tag out in a folder of its own, so the current apps are not touched:

```bash
git worktree add ../edaya_frontend_archive archive/flutter-apps-v1
```

## What the new apps kept

- **Folders and package names**, so releases, checks and web addresses work as before.
- **Android and iOS identifiers, signing aliases and Firebase settings** of Guardian and Teacher. A store release updates the installed app.
- **Sessions, drafts and unsent work** on phones, which are stored under the same names.
- **Browser settings** of Admin and Staff.

The school year chosen in the earlier phone apps is not carried over. The app opens on the current one.

## Documents

Specifications that describe only the earlier apps are marked as archived at the top. Their links to removed files work at the tag. The design reviews, migration notes and [UI inventory](ui-inventory/README.md) keep their original text as a record.
