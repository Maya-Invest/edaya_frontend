import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'guardian_fields.dart';
import 'guardian_profile_controller.dart';
import 'guardian_relationship_controller.dart';

class GuardianRelationship extends LScopedView<GuardianRelationshipController> {
  const GuardianRelationship(this.link, {super.key});
  final Json? link;
  @override
  List<Object?> get args => [link?['studentId']];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<GuardianRelationshipController>(
        () => GuardianRelationshipController(
          scope.find<GuardianProfileController>(),
          link,
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    GuardianRelationshipController controller,
  ) {
    final c = controller;
    final t = context.t;
    final label = context.labels.guardianField;
    final draft = c.draft;
    final busy = c.busy;
    final chosen = c.chosen;
    final person =
        link?['student'] ??
        c.options.where((s) => s['id'] == chosen).firstOrNull;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.cancel},
      child: StaffScrollPage(
        child: DeskPage(
          reading: true,
          title: link == null
              ? t('Lier un élève', 'Link student')
              : t('Modifier le lien', 'Edit relationship'),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              Text(c.profile.displayName, style: context.type.titleMedium),
              if (chosen == null) ...[
                TextField(
                  autofocus: true,
                  controller: c.search,
                  onChanged: c.find,
                  decoration: InputDecoration(
                    labelText: t('Rechercher un élève', 'Search students'),
                  ),
                ),
                if (!c.loading && c.options.isEmpty && !c.error)
                  Text(t('Aucun élève disponible.', 'No students available.')),
                for (final row in c.options)
                  ListTile(
                    title: Text(name(row)),
                    subtitle: row['identifier'] == null
                        ? null
                        : Text(row['identifier']),
                    onTap: () => c.choose(row['id']),
                  ),
                if (c.more)
                  TextButton(
                    onPressed: c.loading ? null : () => c.load(append: true),
                    child: Text(t('Afficher plus', 'Show more')),
                  ),
              ] else ...[
                DeskGroup([
                  if (person != null) Text(name(person)),
                  if (link == null)
                    TextButton(
                      onPressed: busy ? null : c.clear,
                      child: Text(t('Changer d’élève', 'Change student')),
                    ),
                ]),
                Text(
                  t('Lien avec l’élève', 'Relationship'),
                  style: context.type.titleMedium,
                ),
                DeskGroup([
                  for (final key in c.relations)
                    ChoiceChip(
                      label: Text(label(key)),
                      selected: c.relation == key,
                      onSelected: busy
                          ? null
                          : (_) => c.change('relationship', key),
                    ),
                ]),
                Column(
                  children: [
                    for (final key in linkFlags)
                      CheckboxListTile(
                        value: draft[key],
                        onChanged: busy
                            ? null
                            : (value) => c.change(key, value),
                        title: Text(label(key)),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                      ),
                  ],
                ),
                Text(
                  label('emergencyContactPriority'),
                  style: context.type.titleMedium,
                ),
                DeskGroup([
                  ChoiceChip(
                    label: Text(t('Aucune', 'None')),
                    selected: c.priority == null,
                    onSelected: busy
                        ? null
                        : (_) => c.change('emergencyContactPriority', null),
                  ),
                  for (final priority in c.priorities)
                    ChoiceChip(
                      label: Text(
                        c.taken.contains(priority)
                            ? t('$priority pris', '$priority taken')
                            : '$priority',
                      ),
                      selected: c.priority == priority,
                      onSelected: busy || c.taken.contains(priority)
                          ? null
                          : (_) =>
                                c.change('emergencyContactPriority', priority),
                    ),
                ]),
                for (final entry in c.fields.entries)
                  TextField(
                    controller: entry.value,
                    readOnly: busy,
                    onChanged: (text) => c.change(entry.key, text),
                    maxLines: 2,
                    decoration: InputDecoration(labelText: label(entry.key)),
                  ),
              ],
              if (c.loading || busy) const LinearProgressIndicator(),
              if (c.error)
                DeskGroup([
                  Text(
                    t(
                      'Vérifiez le lien et la priorité.',
                      'Check the relationship and priority.',
                    ),
                  ),
                  TextButton(
                    onPressed: c.retry,
                    child: Text(t('Réessayer', 'Retry')),
                  ),
                ]),
              DeskGroup([
                TextButton(
                  onPressed: busy ? null : c.cancel,
                  child: Text(t('Annuler', 'Cancel')),
                ),
                if (chosen != null)
                  FilledButton(
                    onPressed: c.valid ? c.submit : null,
                    child: Text(t('Enregistrer', 'Save')),
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
