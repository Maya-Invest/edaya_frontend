import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../core/scope.dart';

/// Which school and which year everything below belongs to.
class SchoolSwitch extends StatelessWidget {
  const SchoolSwitch({super.key, required this.rail, this.onGo});

  final bool rail;
  final VoidCallback? onGo;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final work = context.work;
    final year = work.year?.s('name') ?? context.t('No school year', 'Aucune année');
    return Padding(
      padding: EdgeInsets.fromLTRB(rail ? 10 : 12, Gap.xs, rail ? 10 : 12, Gap.xs),
      child: Popover(
        width: 320,
        anchor: (context, toggle, open) => Semantics(
          button: true,
          expanded: open,
          label: context.t(
            'School and year: ${work.member.label}, $year',
            'École et année : ${work.member.label}, $year',
          ),
          excludeSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(Corner.control),
            hoverColor: Colors.white12,
            focusColor: Colors.white24,
            onTap: toggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
              child: Row(
                mainAxisAlignment: rail ? MainAxisAlignment.center : MainAxisAlignment.start,
                children: [
                  Theme(
                    data: edayaTheme(Brightness.dark),
                    child: Crest(seed: work.schoolId, name: work.member.label, size: 34),
                  ),
                  if (!rail) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            work.member.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.titleSmall!.copyWith(color: c.onFrame),
                          ),
                          Text(
                            year,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.labelSmall!.copyWith(color: c.onFrameMuted),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.unfold_more, size: 18, color: c.onFrameMuted),
                  ],
                ],
              ),
            ),
          ),
        ),
        content: (context, close) => _Choices(close: close, onGo: onGo),
      ),
    );
  }
}

class _Choices extends StatefulWidget {
  const _Choices({required this.close, this.onGo});
  final VoidCallback close;
  final VoidCallback? onGo;

  @override
  State<_Choices> createState() => _ChoicesState();
}

class _ChoicesState extends State<_Choices> with LevitStateMixin {
  late final _member = own(LxVar<Membership>(context.work.member, isSensitive: true));

  Future<void> _go(BuildContext context, Membership member, String? yearId) async {
    final session = context.session;
    final work = context.work;
    final nav = context.nav;
    if (identical(member, work.member) && yearId == work.yearId) return widget.close();
    if (!await context.drafts.confirmLeave(context)) return;
    widget.close();
    widget.onGo?.call();
    nav.forget();
    // The address stays. A page the new school does not open says so itself.
    await session.restore(selected: member, yearId: yearId);
  }

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    final session = context.session;
    return LWatch(() {
      final member = _member();
      return ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: Gap.sm),
        children: [
          if (work.members.length > 1) ...[
            _Label(context.t('School', 'École')),
            for (final m in work.members)
              PopoverOption(
                label: m.label,
                leading: Crest(seed: m.school, name: m.label, size: 26),
                selected: identical(m, member),
                onTap: () => _member.value = m,
              ),
            const Divider(height: 14),
          ],
          _Label(context.t('School year', 'Année scolaire')),
          Reads<List<Json>>(
            key: ValueKey(member.actor),
            waiting: const Padding(
              padding: EdgeInsets.all(Gap.lg),
              child: Center(child: Loader(size: 20)),
            ),
            load: () async => identical(member, work.member)
                ? yearsFor(work.catalog, member)
                : yearsFor(
                    await session.client(member).getAcademicContext({'schoolId': member.school}),
                    member,
                  ),
            builder: (context, years) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (years.isEmpty)
                  PopoverOption(
                    label: context.t('Open without a year', 'Ouvrir sans année'),
                    onTap: () => _go(context, member, null),
                  ),
                for (final year in years)
                  PopoverOption(
                    label: year.s('name'),
                    detail: switch (year['status']) {
                      'published' => null,
                      'archived' => context.t('Archived', 'Archivée'),
                      _ => context.t('Being prepared', 'En préparation'),
                    },
                    selected: identical(member, work.member) && year.id == work.yearId,
                    onTap: () => _go(context, member, year.id),
                  ),
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gap.md, 6, Gap.md, 4),
    child: Text(text, style: context.type.labelSmall),
  );
}
