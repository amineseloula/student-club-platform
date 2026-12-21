import { useCallback, useState } from 'react';
import Button from '../../components/Button/Button';
import { Checkbox, Field, Select, TextInput } from '../../components/Form/Form';
import { Card, CommandFeedback, Confirmation, Content, ReasonInput, Results, Workspace } from './Workspace';
import { afterCursor, dateLabel, hasScope, scopes, timestamp, useConfirmation, useMutation, usePages, useResource, useWorkspace } from './workspaceHooks';
import { clubDateTime } from './clubCalendar';
import { completionCopy } from './completionCopy';
import styles from './Workspace.module.css';

const yearCursor = (page) => page.next_before;
const valueOf = (fields, name) => String(fields.get(name) || '').trim() || null;
const yearOptions = (years, prompt) => [{ value: '', label: prompt }, ...years.map((year) => ({ value: year.id, label: year.designation }))];

function ApplicationForm({ standing, years, applications, refresh, selected, setSelected, mutation }) {
  const { auth, api, copy, language } = useWorkspace();
  const submitted = new Map(applications.filter(({ status }) => ['pending', 'approved'].includes(status)).map((item) => [item.year_id, item.status]));
  const year = years.find(({ id }) => id === selected)
    || years.find(({ id, current_intake }) => current_intake && !submitted.has(id)) || years.at(-1);
  const existing = submitted.get(year?.id);
  const intakeOpen = Boolean(year?.current_intake && year.policy_edition_id && year.terms_version && year.terms_text);
  const loadOptions = useCallback((signal) => auth.api.verificationOptions(language, signal), [auth.api, language]);
  const options = useResource(loadOptions, auth.reload, standing.student_verified && intakeOpen && !existing);
  const title = standing.identity ? copy.renewal : copy.application;
  return <Card title={title}>
    {!standing.student_verified ? <p><a href="#/membre/verification">{copy.unverified} · {copy.student}</a></p> : <>
      {!year ? <p>{copy.none}</p> : <>
        <Field label={copy.academicYear} htmlFor="application-year"><Select id="application-year" value={year.id}
          options={yearOptions(years, copy.select).slice(1)} onChange={(event) => setSelected(event.target.value)} /></Field>
        <p>{dateLabel(year.starts_on, language, true)} – {dateLabel(year.ends_on, language, true)}</p>
        {existing ? <p>{existing === 'pending' ? copy.existingRequest : copy.termExists}</p>
          : !intakeOpen ? <p>{copy.intakeClosed}</p> : <Content resource={options}>{(choices) => <form key={year.id} className={styles.form} onSubmit={(event) => {
          event.preventDefault();
          const form = event.currentTarget;
          const fields = new FormData(form);
          const body = {
            year_id: year.id, kind: standing.identity ? 'renewal' : 'initial',
            program_id: fields.get('program'), study_level_id: fields.get('level'),
            policy_edition_id: year.policy_edition_id, terms_version: year.terms_version,
            accept_terms: fields.has('terms'), academic_statement: valueOf(fields, 'academic'),
            additional_evidence: valueOf(fields, 'additional'), late_justification: valueOf(fields, 'late'),
          };
          void mutation.run('membership.submit', body, api.submitApplication, () => { form.reset(); refresh(); });
        }}>
          <p>{copy[year.current_intake]}</p>
          <div className={styles.grid}>
            <Field label={copy.program} htmlFor="membership-program" required><Select id="membership-program" name="program" required
              options={[{ value: '', label: copy.select }, ...choices.programs.map(({ id, label }) => ({ value: id, label }))]} /></Field>
            <Field label={copy.level} htmlFor="membership-level" required><Select id="membership-level" name="level" required
              options={[{ value: '', label: copy.select }, ...choices.study_levels.map(({ id, label }) => ({ value: id, label }))]} /></Field>
          </div>
          {year.evidence_rules && <p><strong>{copy.evidenceRules}</strong> · {year.evidence_rules}</p>}
          <ReasonInput id="membership-evidence" name="academic" label={copy.evidence} required={false} />
          {year.requires_additional_evidence && <ReasonInput id="extra-evidence" name="additional" label={copy.additionalEvidence} />}
          {year.current_intake === 'late' && <><p>{year.late_criteria}</p><ReasonInput id="late-reason" name="late" label={copy.lateReason} /></>}
          <div className={styles.terms}><strong>{copy.termsOfMembership} · {year.terms_version}</strong><p>{year.terms_text}</p></div>
          <Checkbox name="terms" label={copy.acceptTerms} required />
          <Button type="submit" disabled={mutation.busy}>{title}</Button>
        </form>}</Content>}
      </>}
    </>}
  </Card>;
}

export function MembershipPage() {
  const { api, auth, copy, language } = useWorkspace();
  const standing = useResource(api.standing, auth.reload);
  const years = usePages(api.years, auth.reload, true, yearCursor);
  const applications = usePages(api.applications, auth.reload);
  const terms = usePages(api.terms, auth.reload);
  const [year, setYear] = useState('');
  const mutation = useMutation(auth.reload);
  const confirmation = useConfirmation();
  const refresh = () => { standing.refresh(); applications.refresh(); terms.refresh(); void auth.reload(); };
  const calendar = [...(years.page?.items || [])].reverse();
  const yearNames = new Map(calendar.map(({ id, designation }) => [id, designation]));
  return <Workspace title={copy.membership} activePage="membership">
    <Card title={copy.account}><Content resource={standing}>{(record) => <dl className={styles.facts}>
      <div><dt>{copy.member}</dt><dd>{record.active_membership ? copy.memberActive : copy.memberInactive}</dd></div>
      <div><dt>{copy.dues}</dt><dd>{record.dues_satisfied === true ? copy.covered : record.dues_satisfied === false ? copy.uncovered : copy.coverageUnknown}</dd></div>
      {record.identity && <div><dt>{copy.clubNumber}</dt><dd><bdi>{record.identity.permanent_number}</bdi></dd></div>}
    </dl>}</Content></Card>
    <Content resource={standing}>{(record) => <Content resource={years}>{() => <ApplicationForm standing={record}
      years={calendar} applications={applications.page?.items || []} selected={year} setSelected={setYear}
      refresh={refresh} mutation={mutation} />}</Content>}</Content>
    <CommandFeedback mutation={mutation} />
    {years.error && years.page && <Content resource={years}>{() => null}</Content>}
    {years.cursor && <Button variant="secondary" onClick={years.more} disabled={years.loadingMore}>{copy.next} · {copy.academicYear}</Button>}
    <Results title={copy.termsHistory} list={terms}>
      {(term) => <><strong>{term.year_designation} · {copy[term.status]}</strong>
        <span>{dateLabel(term.effective_from, language)} – {dateLabel(term.effective_until, language)}</span></>}
    </Results>
    <Results title={copy.applications} list={applications}>
      {(item) => <><strong>{copy[item.status] || item.status} · {copy[item.kind === 'renewal' ? 'renewal' : 'application']}</strong>
        {yearNames.has(item.year_id) && <span>{yearNames.get(item.year_id)}</span>}
        <time dateTime={item.submitted_at}>{dateLabel(item.submitted_at, language)}</time>
        {item.decision_reason && <p>{item.decision_reason}</p>}
        {item.status === 'pending' && <div><Button variant="danger" disabled={mutation.busy} onClick={(event) => confirmation.confirm(
          copy.withdrawRequest, () => mutation.run(item.id, {}, (body) => api.withdrawApplication(item.id, body), refresh),
          undefined, event.currentTarget,
        )}>{copy.withdrawRequest}</Button></div>}</>}
    </Results>
    <Confirmation confirmation={confirmation} />
  </Workspace>;
}

export function MembershipReviewPage() {
  const { api, auth, copy, language } = useWorkspace();
  const queue = usePages(api.reviewApplications, auth.reload);
  const [selected, setSelected] = useState(null);
  const load = useCallback((signal) => api.reviewApplication(selected, signal), [api, selected]);
  const current = useResource(load, auth.reload, Boolean(selected));
  const mutation = useMutation(auth.reload);
  const confirmation = useConfirmation();
  function decide(event) {
    event.preventDefault();
    const fields = new FormData(event.currentTarget);
    const outcome = fields.get('outcome');
    const reason = valueOf(fields, 'reason');
    const action = outcome === 'recuse' ? api.recuseApplication : api.decideApplication;
    const body = outcome === 'recuse' ? { reason } : { reason, outcome };
    confirmation.confirm(copy[outcome === 'recuse' ? 'recuse' : outcome === 'approved' ? 'approve' : 'reject'],
      () => mutation.run(`${selected}/${outcome}`, body, (values) => action(selected, values), () => { queue.refresh(); current.refresh(); }),
      undefined, event.nativeEvent.submitter);
  }
  return <Workspace board title={copy.applications} activePage="applications">
    <Results list={queue} title={copy.history}>{(item) => <div className={styles.actions}>
      <strong>{item.recused ? copy.recused : copy[item.status] || item.status}</strong><span>{dateLabel(item.submitted_at, language)}</span>
      <Button variant="secondary" onClick={() => setSelected(item.id)}>{copy.caseDetails}</Button>
    </div>}</Results>
    {selected && <Card title={copy.caseDetails}><Content resource={current}>{(item) => <>
      <p>{copy[item.status] || item.status} · {copy[item.kind === 'initial' ? 'application' : 'renewal']}</p>
      {item.terms_version && <p>{copy.termsOfMembership} · <bdi>{item.terms_version}</bdi> · {dateLabel(item.terms_accepted_at, language)}</p>}
      {item.academic_statement && <p>{copy.evidence} · {item.academic_statement}</p>}
      {item.additional_evidence && <p>{copy.additionalEvidence} · {item.additional_evidence}</p>}
      {item.late_justification && <p>{copy.lateReason} · {item.late_justification}</p>}
      {hasScope(auth.account, scopes.roles) && <details><summary>{copy.subjectRef}</summary><bdi>{item.person_id}</bdi></details>}
      {item.decision_reason && <p>{item.decision_reason}</p>}
      {item.recused ? <p>{copy.recused}</p> : item.status === 'pending' && <form key={selected} className={styles.form} onSubmit={decide}>
        <Field label={copy.basis} htmlFor="membership-outcome" required><Select id="membership-outcome" name="outcome" required defaultValue=""
          options={[{ value: '', label: copy.select }, { value: 'approved', label: copy.approve }, { value: 'rejected', label: copy.reject }, { value: 'recuse', label: copy.recuse }]} /></Field>
        <ReasonInput id="membership-basis" label={copy.reason} />
        <Button type="submit" disabled={mutation.busy}>{copy.confirmAction}</Button>
      </form>}
    </>}</Content></Card>}
    <CommandFeedback mutation={mutation} /><Confirmation confirmation={confirmation} />
  </Workspace>;
}

function NamedTerms({ year, refreshYear }) {
  const { auth, api, copy, language } = useWorkspace();
  const labels = completionCopy(language);
  const load = useCallback((cursor, signal) => api.calendarTerms(year.id, cursor, signal), [api, year.id]);
  const terms = usePages(load, auth.reload, true, afterCursor);
  const [selected, selectTerm] = useState(null);
  const mutation = useMutation(auth.reload);
  const confirmation = useConfirmation();
  const today = clubDateTime(new Date().toISOString()).slice(0, 10);
  const canAdd = year.ends_on > today;
  return <>
    <Results title={labels.terms} list={terms}>{(term) => <>
      <strong><bdi>{term.label}</bdi></strong>
      <p>{dateLabel(term.starts_on, language, true)} – {dateLabel(term.ends_on, language, true)}</p>
      {term.starts_on > today && <Button variant="secondary" onClick={() => selectTerm(term)}>{labels.editTerm}</Button>}
    </>}</Results>
    <Card title={selected ? labels.editTerm : labels.newTerm}>
      <p>{labels.calendarLimits}</p>
      {canAdd && <form key={selected?.id || 'new'} className={styles.form} onSubmit={(event) => {
        event.preventDefault();
        const form = event.currentTarget;
        const data = new FormData(form);
        const body = { label: valueOf(data, 'label'), starts_on: data.get('starts_on'),
          ends_on: data.get('ends_on'), expected_revision: year.revision };
        const title = selected ? labels.editTerm : labels.newTerm;
        confirmation.confirm(title, () => mutation.run(title, body, (values) => api.saveTerm(year.id, values, selected?.id),
          () => { form.reset(); selectTerm(null); terms.refresh(); refreshYear(); }), undefined, event.nativeEvent.submitter);
      }}>
        <Field label={labels.term} htmlFor="term-label" required><TextInput id="term-label" name="label" required
          maxLength={120} defaultValue={selected?.label} /></Field>
        <div className={styles.grid}>
          <Field label={copy.from} htmlFor="term-start" required><TextInput id="term-start" name="starts_on"
            type="date" min={year.starts_on} max={year.ends_on} defaultValue={selected?.starts_on} required /></Field>
          <Field label={labels.exclusive} htmlFor="term-end" required><TextInput id="term-end" name="ends_on"
            type="date" min={year.starts_on} max={year.ends_on} defaultValue={selected?.ends_on} required /></Field>
        </div>
        <div className={styles.actions}>
          <Button type="submit" disabled={mutation.busy}>{selected ? labels.editTerm : labels.newTerm}</Button>
          {selected && <Button variant="secondary" onClick={() => selectTerm(null)}>{copy.cancel}</Button>}
        </div>
      </form>}
      {mutation.error?.status === 409 && <Button variant="secondary" onClick={() => { refreshYear(); terms.refresh(); }}>{copy.retry}</Button>}
      <CommandFeedback mutation={mutation} /><Confirmation confirmation={confirmation} />
    </Card>
  </>;
}

export function CalendarPage() {
  const { api, auth, copy, language } = useWorkspace();
  const years = usePages(api.years, auth.reload, true, yearCursor);
  const approved = usePages(api.policies, auth.reload, true, afterCursor);
  const labels = completionCopy(language);
  const [selection, selectYear] = useState('');
  const [policySelection, selectPolicy] = useState(null);
  const load = useCallback((signal) => api.year(selection, signal), [api, selection]);
  const record = useResource(load, auth.reload, Boolean(selection));
  const confirmation = useConfirmation();
  const mutation = useMutation(auth.reload);
  const models = years.page?.items || [];
  function editForm(year) {
    const formKey = `${year?.id ?? 'new'}/${year?.revision ?? 0}`;
    const versions = new Map((approved.page?.items || []).map((item) => [item.id, item]));
    if (year?.policy_edition_id && !versions.has(year.policy_edition_id)) {
      versions.set(year.policy_edition_id, { edition: year.policy_edition_id, version: year.terms_version,
        evidence_rules: year.evidence_rules, requires_additional_evidence: year.requires_additional_evidence });
    }
    const policy = policySelection?.formKey === formKey ? policySelection.id : year?.policy_edition_id || '';
    const selected = versions.get(policy);
    const policies = [...versions].map(([value, item]) => ({ value,
      label: `${labels.policyEdition} ${item.edition} · ${labels.policyTerms} ${item.version}` }));
    return <form className={styles.form} key={formKey} onSubmit={(event) => {
      event.preventDefault();
      const data = new FormData(event.currentTarget);
      const body = { year_designation: valueOf(data, 'name'), starts_on: data.get('starts_on'), ends_on: data.get('ends_on'),
        applications_open: timestamp(data.get('applications_open'), year?.applications_open),
        applications_close: timestamp(data.get('applications_close'), year?.applications_close),
        late_opening: timestamp(data.get('late_opening'), year?.late_opening),
        late_closing: timestamp(data.get('late_closing'), year?.late_closing),
        late_criteria: valueOf(data, 'criteria'), membership_policy_edition_id: data.get('policy') };
      confirmation.confirm(copy.save, () => mutation.run(year?.id || 'calendar.create', body,
        (values) => api.saveYear(values, year?.id, year?.revision), (saved) => { selectYear(saved.id); years.refresh(); record.refresh(); }),
      undefined, event.nativeEvent.submitter);
    }}>
      <Field label={copy.designation} htmlFor="calendar-name" required><TextInput id="calendar-name" name="name" defaultValue={year?.designation} required maxLength={120} /></Field>
      <div className={styles.grid}>
        {[['starts_on', copy.from], ['ends_on', copy.until]].map(([key, label]) => <Field key={key} label={label} htmlFor={key} required>
          <TextInput id={key} name={key} type="date" defaultValue={year?.[key]} required /></Field>)}
        {[['applications_open', copy.opens], ['applications_close', copy.closes], ['late_opening', copy.lateOpens], ['late_closing', copy.lateCloses]].map(([key, label]) =>
          <Field key={key} label={label} htmlFor={key}><TextInput id={key} name={key} type="datetime-local" step="0.001" defaultValue={clubDateTime(year?.[key])} /></Field>)}
      </div>
      <p>{copy.localTime}</p>
      <Field label={copy.lateCriteria} htmlFor="late-criteria"><TextInput id="late-criteria" name="criteria" defaultValue={year?.late_criteria ?? ''} maxLength={2000} /></Field>
      <Field label={copy.policy} htmlFor="calendar-policy" required><Select id="calendar-policy" name="policy" required
        aria-describedby={selected ? 'calendar-policy-evidence' : undefined}
        value={policy} onChange={(event) => selectPolicy({ formKey, id: event.target.value })}
        options={[{ value: '', label: copy.select }, ...policies]} /></Field>
      {selected && <div id="calendar-policy-evidence" aria-live="polite">
        {selected.evidence_rules && <p><bdi>{selected.evidence_rules}</bdi></p>}
        <p>{selected.requires_additional_evidence ? labels.extraEvidenceRequired : labels.noExtraEvidence}</p>
      </div>}
      <Button type="submit" disabled={mutation.busy || policies.length === 0}>{copy.save}</Button>
    </form>;
  }
  return <Workspace board title={copy.calendar} activePage="calendar">
    <Card title={copy.academicYear}>
      <Content resource={years}>{() => <Field label={copy.academicYear} htmlFor="calendar-year"><Select id="calendar-year" value={selection}
        options={yearOptions(models, copy.createYear)} onChange={(event) => selectYear(event.target.value)} /></Field>}</Content>
      {years.cursor && <Button variant="secondary" onClick={years.more} disabled={years.loadingMore}>{copy.next}</Button>}
      <Content resource={approved}>{() => approved.page?.items.length === 0 ? <p>{labels.noPolicy}</p> : null}</Content>
      {approved.cursor && <Button variant="secondary" onClick={approved.more} disabled={approved.loadingMore}>{copy.next}</Button>}
      {selection ? <Content resource={record}>{(year) => <><p>{dateLabel(year.starts_on, language, true)} – {dateLabel(year.ends_on, language, true)}</p>{editForm(year)}</>}</Content>
        : (years.data && approved.data ? editForm(null) : null)}
      {mutation.error?.status === 409 && selection && <Button variant="secondary" onClick={record.refresh}>{copy.retry}</Button>}
      <CommandFeedback mutation={mutation} />
    </Card><Confirmation confirmation={confirmation} />
    {record.data && <NamedTerms key={record.data.id} year={record.data} refreshYear={record.refresh} />}
  </Workspace>;
}
