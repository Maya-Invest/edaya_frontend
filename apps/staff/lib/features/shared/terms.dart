import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/school_period.dart';
import '../../core/scope.dart';

/// The term a list shows: the one in the address, else the last one read.
Json? termOf(Workspace work, String? id) =>
    schoolPeriod(work, Uri(queryParameters: {'periodId': ?id}));

/// Switches the term of a whole page. The choice follows to other pages.
class TermSwitch extends StatelessWidget {
  const TermSwitch(this.bench, {super.key});
  final Bench bench;

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    final terms = schoolPeriods(work);
    if (terms.length < 2) return const SizedBox.shrink();
    return Segmented<String?>(
      label: context.t('Term', 'Période'),
      value: termOf(work, bench.filterOrNull('periodId'))?.id,
      options: {for (final p in terms) p.id: p.s('name')},
      onChanged: (id) {
        rememberSchoolPeriod(work, id);
        bench.setFilter({'periodId': id});
      },
    );
  }
}

/// Reports, evaluations and lists can be read only once a year has terms.
class NoTerms extends StatelessWidget {
  const NoTerms({super.key});

  @override
  Widget build(BuildContext context) => Notice(
    context.t(
      'This school year has no terms yet. Add them in Set-up → School years.',
      'Cette année n’a pas encore de périodes. Ajoutez-les dans Configuration → Années scolaires.',
    ),
  );
}
