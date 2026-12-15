"""Extra scenarios applied only to a temporary copy of the Rust demo."""


def lists(data):
    services = data['schools'][0]['history']['services']
    template = next(row for row in services if row['id'] == 'ci-cat-meals')
    services.extend(dict(template, id=f'qa-fee-{index}', name=f'QA Lunch {index:02d}')
                    for index in range(1, 53))


def workspace(data, recovery=False):
    school = data['schools'][0]
    school['years'].append(dict(school['years'][0], id='qa-previous', name='QA Previous', status='archived',
                                startDate='2025-09-14T00:00:00.000Z',
                                endDate='2026-07-09T00:00:00.000Z',
                                createdAt='2025-09-01T00:00:00.000Z'))
    next(row for row in school['subjects'] if row['id'] == 'ci-subj-eps')['isOptional'] = True
    for item in school['classSubjects']:
        if item['subjectId'] == 'ci-subj-eps':
            item['isOffered'] = True
    if recovery:
        history = school['history']
        history['services'].append(dict(history['services'][2], id='qa-fee',
            name='QA meals recovery', autoBilling={'mode': 'matching', 'gradeLevelIds': ['ci-gl-6']}))
        history['failedBillingServices'] = ['qa-fee']
        email = 'qa-photo@family.test'
        subject = '$account:' + str(len(data['emails']))
        data['emails'].append(email)
        school['guardians'].append(dict(school['guardians'][0], id='qa-photo-guardian',
            subjectId=subject, firstName='QA', lastName='Family', email=email, phone=None))
        school['profiles'].append(dict(kind='guardian', schoolId=school['school']['id'],
            actorId='qa-photo-guardian', subjectId=subject, grants=[]))
        school['students'].append(dict(school['students'][0], id='qa-photo-pupil',
            firstName='QA', lastName='Portrait'))
        school['enrollments'].append(dict(school['enrollments'][0], id='qa-photo-enrollment',
            studentId='qa-photo-pupil',classGroupId='ci-3a', enrollmentIndex=90))
        school['links'].append(dict(school['links'][0], id='qa-photo-link',
            studentId='qa-photo-pupil', guardianId='qa-photo-guardian'))


def attendance(data):
    school = data["schools"][0]
    school_id = school["school"]["id"]
    assert school_id == "sch-edaya-ci-cocody"
    email = "attendance-teacher@roster.test"
    subject = f"$account:{len(data['emails'])}"
    data["emails"].append(email)
    teacher = "qa-register-teacher"
    school["teachers"].append(dict(school["teachers"][0], id=teacher,
        firstName="QA", lastName="Lessons", subjectId=subject, email=email))
    school["profiles"].append(dict(kind="teacher", schoolId=school_id,
        actorId=teacher, subjectId=subject, grants=[]))
    template = school["history"]["assessments"][0]
    school["history"]["assessments"].append(dict(template, id="qa-register-quiz",
        title="QA nonlesson", classGroupId="qa-register-session",
        classSubjectId="qa-register-session-math"))
    for mode, name in [("daily", "Day"), ("session", "Session")]:
        group = f"qa-register-{mode}"
        offering = f"{group}-math"
        school["classes"].append(dict(school["classes"][0], id=group,
            name=f"QA Register {name}", attendanceMode=mode))
        sample = next(s for s in school["classSubjects"] if s["id"] == "ci-cs-6a-math")
        school["classSubjects"].append(dict(sample, id=offering, classGroupId=group))
        for role, key, value in [("subject", "classSubjectId", offering),
                                  ("homeroom", "classGroupId", group)]:
            sample = next(a for a in school["assignments"] if a["kind"] == role)
            school["assignments"].append(dict(sample, id=f"qa-{role}-{mode}",
                teacherId=teacher, **{key: value}))
        for index, surname in enumerate(["Abel", "Benoit", "Clara"], 1):
            student = f"{group}-{index}"
            school["students"].append(dict(school["students"][0], id=student,
                firstName=f"QA{name}", lastName=surname))
            school["enrollments"].append(dict(school["enrollments"][0],
                id=f"enrol-{student}", studentId=student, classGroupId=group,
                enrollmentIndex=index))
        for index, status in enumerate(["pending", "cancelled"]):
            lesson = f"{group}-lesson-{index}"
            day = f"2026-11-{17 + index:02d}"
            school["lessons"].append(dict(school["lessons"][0], id=lesson,
                scheduleId=f"schedule-{lesson}", classGroupId=group,
                classSubjectId=offering, timetableTeacherIds=[teacher],
                displayLabel=f"QA {name} {status}", status=status,
                startsAt=f"{day}T{8 + (mode == 'daily'):02d}:15:00.000Z",
                endsAt=f"{day}T{9 + (mode == 'daily'):02d}:00:00.000Z"))


def grading(data):
    school = data["schools"][0]
    template = school["classes"][0]
    assert template["id"] == "ci-6a"
    school["classes"].append(dict(template, id="grading-lab", name="Grading Lab"))
    offering = next(s for s in school["classSubjects"] if s["id"] == "ci-cs-6a-math")
    school["classSubjects"].append(dict(offering, id="lab-math", classGroupId="grading-lab"))
    teacher = next(a for a in school["assignments"] if a.get("classSubjectId") == offering["id"])
    school["assignments"].append(dict(teacher, id="lab-assignment", classSubjectId="lab-math"))
    for index, first in enumerate(["Aya", "Baba"], 1):
        student_id = f"lab-{index}"
        school["students"].append(dict(school["students"][0], id=student_id,
                                       firstName=first, lastName="Synthetic"))
        school["enrollments"].append(dict(school["enrollments"][0], id=f"lab-enr-{index}",
                                          enrollmentIndex=index, studentId=student_id,
                                          classGroupId="grading-lab"))
    school["periods"].append(dict(school["periods"][0], id="lab-annual", name="Annual Lab",
                                   type="annual", endDate=school["years"][0]["endDate"]))


def invitation(script):
    # This serves static legal content to the Rust parser. Auth and terms
    # version checks still run in the worker. No external requests leave it.
    enable = 'if (schools) {'
    outgoing = 'outboundService: () => {'
    if script.count(enable) != 1 or script.count(outgoing) != 1:
        raise RuntimeError('Review updated local test transport before running')
    script = script.replace(enable, enable + "\n  bindings.AUTH_TERMS_MODE = 'live'")
    script = script.replace(outgoing, """outboundService: request => {
          const legal = {
            'https://edayaplus.com/conditions-utilisation/': ['fr', 'Conditions locales', 'Test hors ligne'],
            'https://edayaplus.com/en/terms/': ['en', 'Local test terms', 'Offline test'],
          }[request.url]
          if (request.method === 'GET' && legal) {
            const [lang, title, paragraph] = legal
            return new LocalResponse(
              `<!doctype html><html lang="${lang}"><main class="legal">
               <h1>${title}</h1><h2>QA</h2><p>${paragraph}</p></main></html>`,
              {headers:{'content-type':'text/html; charset=utf-8'}})
          }""")
    return script


def families(data):
    """Create a dedicated roster so a ten-person result can be published."""
    school = data['schools'][0]
    # A new class keeps the existing attendance history and placements intact.
    school['classes'].append(dict(school['classes'][0], id='qa-family', name='Family Lab'))
    sample = next(c for c in school['classSubjects'] if c['id'] == 'ci-cs-6a-math')
    school['classSubjects'].append(dict(sample, id='qa-family-math', classGroupId='qa-family'))
    teacher = next(a for a in school['assignments'] if a.get('classSubjectId') == sample['id'])
    school['assignments'].append(dict(teacher, id='qa-math-assignment', classSubjectId='qa-family-math'))
    for i in range(1, 11):
        email = f'qa-review-{i}@family.test'
        account = '$account:' + str(len(data['emails']))
        data['emails'].append(email)
        guardian = f'qa-reviewer-{i}'
        school['guardians'].append(dict(school['guardians'][0], id=guardian,
            subjectId=account, firstName='QA', lastName=f'Reviewer{i}', email=email, phone=None))
        school['profiles'].append(dict(kind='guardian', schoolId=school['school']['id'],
            actorId=guardian, subjectId=account, grants=[]))
        student = f'qa-family-{i}'
        school['students'].append(dict(school['students'][0], id=student,
            firstName=f'QA{i}', lastName='Feedback'))
        school['enrollments'].append(dict(school['enrollments'][0], id=f'qa-entry-{i}',
            studentId=student, classGroupId='qa-family', enrollmentIndex=i))
        school['links'].append(dict(school['links'][0], id=f'qa-link-{i}',
            studentId=student, guardianId=guardian))
