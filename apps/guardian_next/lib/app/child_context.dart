import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../design/components/person_avatar.dart';
import '../features/context/academic_year_controller.dart';
import '../features/context/student_context_controller.dart';
import '../live/runtime.dart';
import '../mock/mock_store.dart';
import 'guardian_words.dart';
import 'feature_roots.dart';

typedef ChildSummary = ({
  String id,
  String name,
  String initials,
  String? photoUrl,
});

/// The selected child and siblings of the same school, live or sample.
({ChildSummary? child, List<ChildSummary> siblings, String detail})
watchChildContext(BuildContext context) {
  if (!prototypeIsLive(context)) {
    final store = context.levit.find<MockStore>();
    final active = store.activeStudent;
    return (
      child: (
        id: active.id,
        name: active.fullName,
        initials: active.initials,
        photoUrl: null,
      ),
      siblings: [
        for (final child in store.students)
          if (child.id != active.id && child.schoolId == active.schoolId)
            (
              id: child.id,
              name: child.fullName,
              initials: child.initials,
              photoUrl: null,
            ),
      ],
      detail: [store.selectedYear, store.activeSchool.name].join(' · '),
    );
  }
  final student = context.levit.find<StudentContextController>();
  final active = student.activeStudent.value;
  return (
    child: active == null
        ? null
        : (
            id: active.id,
            name: active.fullName,
            initials: active.initials,
            photoUrl: active.photoUrl,
          ),
    siblings: [
      for (final child in student.linkedStudents.value)
        if (child.id != active?.id)
          (
            id: child.id,
            name: child.fullName,
            initials: child.initials,
            photoUrl: child.photoUrl,
          ),
    ],
    detail: [
      student.classLabel.value,
      student.schoolName.value,
      context.levit.find<AcademicYearController>().selectedYearLabel,
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(' · '),
  );
}

void openChildPicker(BuildContext context, String path) => context.push(
  Uri(
    path: '/children',
    queryParameters: {'return': FeatureRoots.rootFor(path)},
  ).toString(),
);

/// The child Home is about, in the frame. Siblings are one tap away;
/// other schools and years are in the picker.
class ChildContextCard extends StatefulWidget {
  const ChildContextCard({super.key, required this.path});

  final String path;

  @override
  State<ChildContextCard> createState() => _ChildContextCardState();
}

class _ChildContextCardState extends State<ChildContextCard> {
  ChildSummary? switching;

  Future<void> _select(ChildSummary child) async {
    if (switching != null) return;
    final root = FeatureRoots.rootFor(widget.path);
    if (!prototypeIsLive(context)) {
      // The sample store is not a Levit read, so refresh the frame here.
      setState(() => context.levit.find<MockStore>().selectStudent(child.id));
      context.go(root);
      return;
    }
    setState(() => switching = child);
    try {
      await context.levit.find<StudentContextController>().selectStudent(
        child.id,
      );
      if (mounted) context.go(root);
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            words(
              context,
              'Impossible de sélectionner cet enfant. Réessayez.',
              'Unable to select this child. Try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => switching = null);
    }
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    final data = watchChildContext(context);
    final child = switching ?? data.child;
    final large = mobileLargeText(context);
    final room = MediaQuery.sizeOf(context).width >= 600 ? 4 : 2;
    final siblings = large || switching != null
        ? const <ChildSummary>[]
        : data.siblings.take(room).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              hint: words(context, 'Changer d’enfant', 'Change child'),
              child: InkWell(
                borderRadius: BorderRadius.circular(MobileCorner.surface),
                onTap: switching != null
                    ? null
                    : () => openChildPicker(context, widget.path),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: child == null
                            ? CircleAvatar(
                                radius: 20,
                                backgroundColor: colors.frameFill,
                                child: Icon(
                                  Icons.person_outline,
                                  color: colors.onFrame,
                                ),
                              )
                            : PersonAvatar(
                                key: ValueKey(child.id),
                                initials: child.initials,
                                photoUrl: child.photoUrl,
                                radius: 20,
                              ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    child?.name ??
                                        words(
                                          context,
                                          'Choisir un enfant',
                                          'Choose a child',
                                        ),
                                    maxLines: large ? 2 : 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.titleMedium?.copyWith(
                                      color: colors.onFrame,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.expand_more,
                                  size: 20,
                                  color: colors.onFrameMuted,
                                ),
                              ],
                            ),
                            Text(
                              switching != null
                                  ? words(context, 'Chargement…', 'Loading…')
                                  : data.detail,
                              maxLines: large ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyMedium?.copyWith(
                                fontSize: MobileText.detail,
                                height: 1.3,
                                color: colors.onFrameMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          for (final sibling in siblings)
            IconButton(
              tooltip: words(
                context,
                'Passer à ${sibling.name}',
                'Switch to ${sibling.name}',
              ),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              padding: EdgeInsets.zero,
              onPressed: () => _select(sibling),
              icon: ExcludeSemantics(
                child: PersonAvatar(
                  key: ValueKey(sibling.id),
                  initials: sibling.initials,
                  photoUrl: sibling.photoUrl,
                  radius: 16,
                  quiet: true,
                ),
              ),
            ),
          IconButton(
            tooltip: words(context, 'Mon profil', 'My profile'),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            color: colors.onFrame,
            onPressed: () => context.push('/account'),
            icon: const Icon(Icons.account_circle_outlined, size: 26),
          ),
        ],
      ),
    );
  });
}

/// The child on a detail page: a photo that reopens the picker.
class ChildContextButton extends StatelessWidget {
  const ChildContextButton({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final child = watchChildContext(context).child;
    if (child == null) return const SizedBox.shrink();
    return IconButton(
      tooltip: words(
        context,
        '${child.name} : changer d’enfant',
        '${child.name}: change child',
      ),
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: () => openChildPicker(context, path),
      icon: ExcludeSemantics(
        child: PersonAvatar(
          initials: child.initials,
          photoUrl: child.photoUrl,
          radius: 16,
        ),
      ),
    );
  });
}
