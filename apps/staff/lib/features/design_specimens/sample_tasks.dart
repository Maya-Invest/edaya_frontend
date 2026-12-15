import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

enum SampleTask { short, wide, review, attendance, grades, keyboard, delayed }

enum SampleDesignation { scored, absent, exempt }

typedef _Grade = ({String score, SampleDesignation designation});

class SampleTasksController extends LevitController {
  final _active = LxVar<SampleTask?>(null);
  final _saved = LxVar(false);
  SampleTask? get active => _active.value;
  bool get saved => _saved.value;
  void open(SampleTask task) {
    _saved.value = false;
    _active.value = task;
  }

  void close({bool saved = false}) {
    _saved.value = saved;
    _active.value = null;
  }
}

class SampleEditorController extends LevitController with LevitTimeMixin {
  SampleEditorController(this.task, this.parent);
  final SampleTask task;
  final SampleTasksController parent;
  final _stage = LxVar(0);
  final _dirty = LxVar(false);
  final _saved = LxVar(false);
  final _busy = LxVar(false);
  final _group = LxVar('');
  final _error = LxVar(false);
  final _marks = LxVar<Map<int, String>>({});
  final _grades = LxVar<Map<int, _Grade>>({});
  final _baseline = LxVar<Map<int, _Grade>>({});
  int get stage => _stage.value;
  bool get saved => _saved.value;
  bool get busy => _busy.value;
  bool get error => _error.value;
  String get group => _group.value;
  String? mark(int id) => _marks.value[id];
  _Grade _draft(int id) =>
      _grades.value[id] ?? (score: '', designation: SampleDesignation.scored);
  SampleDesignation designation(int id) => _draft(id).designation;
  bool recorded(int id) => _baseline.value.containsKey(id);
  bool changed(int id) =>
      _draft(id) !=
      (_baseline.value[id] ??
          (score: '', designation: SampleDesignation.scored));
  Iterable<int> get changes => _grades.value.keys.where(changed);
  bool invalid(int id) {
    if (!changed(id) || designation(id) != SampleDesignation.scored) {
      return false;
    }
    final text = _draft(id).score.trim();
    final score = double.tryParse(text.replaceAll(',', '.'));
    return !RegExp(r'^(?:\d+(?:[.,]\d*)?|[.,]\d+)$').hasMatch(text) ||
        score == null ||
        score > 20;
  }

  bool get canSave =>
      !busy &&
      switch (task) {
        SampleTask.attendance => _dirty.value && _marks.value.length == 2,
        SampleTask.grades => changes.isNotEmpty && !changes.any(invalid),
        _ => true,
      };
  late final name = own(
    TextEditingController(
      text: task == SampleTask.review ? '' : 'Aminata Mariam Koné-Diabaté',
    ),
  );
  late final email = own(TextEditingController(text: 'famille@example.test'));
  late final reason = own(TextEditingController());
  late final gradeFields = List.generate(
    30,
    (_) => own(TextEditingController()),
  );
  late final focus = own(FocusNode());

  @override
  void onInit() {
    super.onInit();
    if (task == SampleTask.delayed) {
      _busy.value = true;
      debounce('form', const Duration(milliseconds: 1200), () {
        _busy.value = false;
      });
    }
  }

  void edited(String value) {
    _dirty.value = true;
    _saved.value = false;
    _error.value = false;
  }

  void setGroup(String? value) {
    _group.value = value ?? '';
    edited(group);
  }

  void attend(int id, String value) {
    _marks.value = {..._marks.value, id: value};
    edited(value);
  }

  void grade(int id, String value, {SampleDesignation? status}) {
    _grades.value = {
      ..._grades.value,
      id: (score: value, designation: status ?? designation(id)),
    };
    _dirty.value = changes.isNotEmpty;
    _saved.value = false;
  }

  void back() => _stage.value--;
  void submit() {
    if (!canSave) return;
    if (task == SampleTask.grades || task == SampleTask.attendance) {
      if (task == SampleTask.grades) {
        _baseline.value = {
          ..._baseline.value,
          for (final id in changes) id: _draft(id),
        };
      }
      _saved.value = true;
      _dirty.value = false;
      return;
    }
    if (name.text.trim().isEmpty || !email.text.contains('@')) {
      _error.value = true;
      focus.requestFocus();
      return;
    }
    if (task == SampleTask.review) {
      _stage.value++;
      if (stage == 2) {
        _saved.value = true;
        _dirty.value = false;
      }
      return;
    }
    _busy.value = true;
    debounce(
      'save',
      const Duration(milliseconds: 300),
      () => parent.close(saved: true),
    );
  }

  Future<void> close(Future<bool> Function() confirm) async {
    if (!_dirty.value || await confirm()) {
      if (!isClosed && !isClosing) parent.close(saved: saved);
    }
  }
}

class SampleTasks extends LScopedView<SampleTasksController> {
  const SampleTasks({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<SampleTasksController>(SampleTasksController.new);

  @override
  Widget buildView(BuildContext context, SampleTasksController controller) {
    final t = context.t;
    final labels = {
      SampleTask.short: t('Formulaire court', 'Short form'),
      SampleTask.wide: t('Formulaire large', 'Wide form'),
      SampleTask.review: t('Vérification', 'Review'),
      SampleTask.attendance: t('Appel', 'Attendance'),
      SampleTask.grades: t('Notes', 'Grades'),
      SampleTask.keyboard: t('Clavier', 'Keyboard'),
      SampleTask.delayed: t('Chargement différé', 'Delayed loading'),
    };
    final current = controller.active;
    if (current != null) return _Editor(current, labels[current]!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.group,
      children: [
        DeskGroup([
          for (final entry in labels.entries)
            OutlinedButton(
              onPressed: () => controller.open(entry.key),
              child: Text(entry.value),
            ),
        ]),
        if (controller.saved) Text(t('Exemple enregistré.', 'Sample saved.')),
        const Divider(),
        Text(
          t('Résultats de référence', 'Sample results'),
          style: context.type.titleMedium,
        ),
        DeskGroup([
          const Text('15,25 / 20'),
          const DeskStatus('A · Excellent', tone: DeskTone.success),
          DeskStatus(t('Absent', 'Absent'), tone: DeskTone.neutral),
          DeskStatus(t('Indisponible', 'Unavailable'), tone: DeskTone.warning),
        ]),
      ],
    );
  }
}

class _Editor extends LScopedView<SampleEditorController> {
  const _Editor(this.task, this.title);
  final SampleTask task;
  final String title;
  @override
  List<Object?> get args => [task];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<SampleEditorController>(
    () => SampleEditorController(task, scope.find<SampleTasksController>()),
  );

  @override
  Widget buildView(BuildContext context, SampleEditorController controller) {
    final c = controller;
    final t = context.t;
    void close() => c.close(
      () async =>
          await showLevitDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              scrollable: true,
              title: Text(
                t('Abandonner les modifications ?', 'Discard changes?'),
              ),
              actions: [
                TextButton(
                  autofocus: true,
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(t('Continuer', 'Keep editing')),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(t('Abandonner', 'Discard')),
                ),
              ],
            ),
          ) ??
          false,
    );
    final wizard = task == SampleTask.review;
    final save = FilledButton(
      onPressed: c.canSave ? c.submit : null,
      child: Text(
        wizard && c.stage == 0
            ? t('Continuer', 'Continue')
            : task == SampleTask.grades
            ? t(
                'Enregistrer (${c.changes.length})',
                'Save (${c.changes.length})',
              )
            : t('Enregistrer', 'Save'),
      ),
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
      child: FocusScope(
        autofocus: true,
        child: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: task == SampleTask.short
                  ? Desk.maxForm
                  : Desk.maxReading,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.group,
              children: [
                DeskGroup([
                  CloseButton(onPressed: close),
                  Text(title, style: context.type.titleMedium),
                ]),
                if (c.busy)
                  const LinearProgressIndicator()
                else if (task == SampleTask.attendance) ...[
                  for (final (id, student) in [
                    'Aminata Mariam Koné-Diabaté',
                    'Benjamin Alexandre de la Fontaine-Montgomery',
                  ].indexed)
                    DeskPanel(
                      children: [
                        Text(student),
                        DeskGroup([
                          for (final item in {
                            'present': t('Présent', 'Present'),
                            'absent': t('Absent', 'Absent'),
                            'late': t('Retard', 'Late'),
                          }.entries)
                            ChoiceChip(
                              selected: c.mark(id) == item.key,
                              onSelected: (_) => c.attend(id, item.key),
                              label: Text(item.value),
                            ),
                        ]),
                      ],
                    ),
                ] else if (task == SampleTask.grades) ...[
                  save,
                  for (final (id, field) in c.gradeFields.indexed)
                    _grade(context, c, id, field),
                ] else if (c.stage == 0) ...[
                  if (c.error)
                    Text(
                      t(
                        'Vérifiez le nom et le courriel.',
                        'Check the name and email.',
                      ),
                      style: TextStyle(color: context.colors.error),
                    ),
                  TextField(
                    autofocus: true,
                    focusNode: c.focus,
                    controller: c.name,
                    onChanged: c.edited,
                    onSubmitted: (_) => c.submit(),
                    decoration: InputDecoration(labelText: t('Nom', 'Name')),
                  ),
                  if (!wizard) ...[
                    TextField(
                      controller: c.email,
                      onChanged: c.edited,
                      onSubmitted: (_) => c.submit(),
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: t('Courriel', 'Email'),
                      ),
                    ),
                    TextField(
                      controller: c.reason,
                      onChanged: c.edited,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: t('Motif facultatif', 'Optional reason'),
                      ),
                    ),
                    if (task == SampleTask.keyboard ||
                        task == SampleTask.delayed)
                      DropdownButtonFormField<String>(
                        initialValue: c.group,
                        onChanged: c.setGroup,
                        items: [
                          for (final value in ['', '6e A', '6e B'])
                            DropdownMenuItem(
                              value: value,
                              child: Text(
                                value.isEmpty ? t('Classe', 'Class') : value,
                              ),
                            ),
                        ],
                      ),
                  ],
                ] else if (c.stage == 1)
                  SelectableText(c.name.text),
                if (c.saved)
                  Semantics(
                    liveRegion: true,
                    child: Text(t('Exemple enregistré.', 'Sample saved.')),
                  ),
                if (!c.busy)
                  DeskGroup([
                    if (c.stage > 0)
                      TextButton(
                        onPressed: c.back,
                        child: Text(t('Retour', 'Back')),
                      ),
                    if (c.stage < 2) save,
                  ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _grade(
    BuildContext context,
    SampleEditorController c,
    int id,
    TextEditingController field,
  ) {
    final t = context.t;
    final student =
        '${['Aminata Koné', 'Binta Diabaté', 'Cheikh Diallo', 'Diarra Traoré', 'Fatou Diop'][id % 5]} ${id + 1}';
    final labels = {
      SampleDesignation.scored: t('Noté', 'Scored'),
      SampleDesignation.absent: t('Absent', 'Absent'),
      SampleDesignation.exempt: t('Dispensé', 'Exempt'),
    };
    return Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Desk.group,
        children: [
          const Divider(height: 1),
          Text(student, style: context.type.titleSmall),
          DeskGroup([
            if (c.designation(id) == SampleDesignation.scored)
              SizedBox(
                width: Desk.search,
                child: TextField(
                  controller: field,
                  onChanged: (value) => c.grade(id, value),
                  textInputAction: TextInputAction.next,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: t('Note / 20', 'Mark / 20'),
                    errorText: c.invalid(id)
                        ? t('Note de 0 à 20', 'Enter 0 to 20')
                        : null,
                  ),
                ),
              ),
            DropdownButton<SampleDesignation>(
              value: c.designation(id),
              onChanged: (status) => c.grade(id, field.text, status: status),
              items: [
                for (final item in labels.entries)
                  DropdownMenuItem(value: item.key, child: Text(item.value)),
              ],
            ),
            if (c.changed(id))
              Text(t('Non enregistré', 'Unsaved'))
            else if (c.recorded(id))
              Text(t('Enregistré', 'Recorded')),
          ]),
        ],
      ),
    );
  }
}
