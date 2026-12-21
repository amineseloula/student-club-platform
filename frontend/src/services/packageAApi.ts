type Ref = string;
type DateValue = string;
type Command<T = object> = T & { idempotency_key: string };
type Reason = Command<{ reason: string }>;
type Standing = 'active' | 'suspended' | 'revoked';
type Page<T> = { items: T[]; next_before: string | null; next_id: Ref | null };
type Call = <T>(path: string, options?: { method?: string; signal?: AbortSignal; body?: object }) => Promise<T>;

export type MembershipYear = {
  id: Ref; designation: string; starts_on: DateValue; ends_on: DateValue; revision: number;
  applications_open: DateValue | null; applications_close: DateValue | null;
  late_opening: DateValue | null; late_closing: DateValue | null; late_criteria: string | null;
  policy_edition_id: Ref | null; terms_version: string | null; terms_text: string | null;
  evidence_rules: string | null; requires_additional_evidence: boolean | null; current_intake: 'regular' | 'late' | null;
};
type YearInput = Command<Pick<MembershipYear, 'starts_on' | 'ends_on' | 'applications_open' |
  'applications_close' | 'late_opening' | 'late_closing' | 'late_criteria'> & {
  year_designation: string; membership_policy_edition_id: Ref;
}>;
type MembershipInput = Command<{
  year_id: Ref; kind: 'initial' | 'renewal'; program_id: Ref; study_level_id: Ref;
  academic_statement?: string | null; additional_evidence?: string | null;
  late_justification?: string | null; policy_edition_id: Ref; terms_version: string; accept_terms: true;
}>;
export type MembershipCase = {
  id: Ref; year_id: Ref; submitted_at: DateValue; status: string; kind: 'initial' | 'renewal';
  terms_version: string | null; terms_accepted_at: DateValue | null; decision_reason: string | null;
  academic_statement: string | null; additional_evidence: string | null; late_justification: string | null;
};
type StaffMembershipCase = MembershipCase & { person_id: Ref; recused: boolean };
type MembershipTerm = {
  id: Ref; year_designation: string; effective_from: DateValue; effective_until: DateValue;
  status: 'scheduled' | 'active' | 'expired';
};
type MembershipStanding = {
  identity: { permanent_number: string; first_admitted_at: DateValue } | null;
  student_verified: boolean; active_membership: boolean; dues_satisfied: boolean | null;
};
type Permission = { permission: string; operation: string; scope: string };
type Role = { id: string; title: string; privileged: boolean; delegable: boolean; permissions: Permission[] };
type Grant = {
  id: Ref; role_id: string; person_id: Ref; starts_at: DateValue; ends_at: DateValue | null;
  status: 'scheduled' | 'within_dates' | 'revoked' | 'expired'; revocation_reason: string | null;
};
type Mandate = {
  id: Ref; person_id: Ref; starts_at: DateValue; ends_at: DateValue; actual_end: DateValue | null;
  status: 'effective' | 'ended' | 'scheduled' | 'unavailable';
};
type Dates = { starts_at: DateValue; ends_at: DateValue; offer_expires: DateValue };
type SuccessionCase = Omit<Dates, 'offer_expires'> & {
  id: Ref; offer_expires: DateValue | null; nominee_person_id: Ref; confirmed_at: DateValue | null;
  status: 'pending' | 'accepted' | 'installed' | 'invalidated' | 'declined' | 'expired';
};
export type Leader = { display_name: string; title: string; starts_at: DateValue; ends_at: DateValue };
type Lifecycle = { account_id: Ref; standing: Standing; last_transition_id: Ref | null };
type Transition = { id: Ref; previous_standing: Standing; new_standing: Standing; decided_at: DateValue; reason: string };
type PrivacyCase = {
  id: Ref; status: 'pending' | 'withdrawn' | 'rejected' | 'policy_blocked';
  received_at: DateValue; resolved_at: DateValue | null; disposition_blocked: boolean;
};
type StaffPrivacyCase = PrivacyCase & { account_id: Ref; resolution_reason: string | null };
type RefPage<T> = { items: T[]; next_after: Ref | null };
type DirectoryEntry = { id: Ref; display_name: string | null; account_id: Ref | null;
  standing: Standing; permanent_number: string | null; active_membership: boolean };
type Offer = SuccessionCase & { outgoing_person_id: Ref; outgoing_name: string | null;
  nominee_name: string | null; current_operator: boolean; proposed_at: DateValue };
type AuditEntry = { id: Ref; occurred_at: DateValue; action: string; result: string;
  actor_id: Ref | null; resource: string | null; resource_id: Ref | null; reason: string | null };
type Policy = { id: Ref; edition: string; version: string; confirmed_at: DateValue;
  evidence_rules: string | null; requires_additional_evidence: boolean };
type ClubSettings = { club_name: string | null; revision: Ref | null; effective_from: DateValue | null };
type CalendarTerm = { id: Ref; label: string; starts_on: DateValue; ends_on: DateValue };
type TermInput = Command<Omit<CalendarTerm, 'id'> & { expected_revision: number }>;

const ref = encodeURIComponent;

export function createPackageAApi(call: Call) {
  const get = <T>(path: string, signal?: AbortSignal) => call<T>(path, { signal });
  const post = <T>(path: string, body: object, method = 'POST') => call<T>(path, { method, body });
  const page = <T>(path: string) => (cursor = '', signal?: AbortSignal) => get<Page<T>>(path + cursor, signal);
  const pageAfter = <T>(path: string) => (cursor = '', signal?: AbortSignal) => get<RefPage<T>>(path + cursor, signal);

  return {
    clubSettings: (signal?: AbortSignal) => get<ClubSettings>('/club-settings', signal),
    saveClubSettings: (body: Command<{ club_name: string; expected_revision: Ref | null }>) =>
      post<ClubSettings>('/club-settings', body, 'PUT'),
    years: (before = '', signal?: AbortSignal) => get<{ items: MembershipYear[]; next_before: DateValue | null }>(
      `/membership-years${before ? `?${new URLSearchParams({ before })}` : ''}`, signal),
    year: (id: Ref, signal?: AbortSignal) => get<MembershipYear>(`/membership-years/${ref(id)}`, signal),
    policies: pageAfter<Policy>('/membership-policy-editions'),
    calendarTerms: (id: Ref, cursor = '', signal?: AbortSignal) =>
      get<RefPage<CalendarTerm>>(`/membership-years/${ref(id)}/calendar-terms${cursor}`, signal),
    saveTerm: (year: Ref, body: TermInput, id?: Ref) => id
      ? post<MembershipYear>(`/membership-years/${ref(year)}/calendar-terms/${ref(id)}`, body, 'PUT')
      : post<MembershipYear>(`/membership-years/${ref(year)}/calendar-terms`, body),
    saveYear: (body: YearInput, id?: Ref, expected_revision?: number) => id
      ? post<MembershipYear>(`/membership-years/${ref(id)}`, { ...body, expected_revision }, 'PUT')
      : post<MembershipYear>('/membership-years', body),
    standing: (signal?: AbortSignal) => get<MembershipStanding>('/me/membership', signal),
    terms: page<MembershipTerm>('/me/membership/terms'),
    applications: page<MembershipCase>('/membership-requests'),
    submitApplication: (body: MembershipInput) => post<MembershipCase>('/membership-requests', body),
    withdrawApplication: (id: Ref, body: Command) => post<MembershipCase>(`/membership-requests/${ref(id)}/withdrawals`, body),
    reviewApplications: page<StaffMembershipCase>('/membership-requests/review-queue'),
    reviewApplication: (id: Ref, signal?: AbortSignal) => get<StaffMembershipCase>(`/membership-requests/review-cases/${ref(id)}`, signal),
    decideApplication: (id: Ref, body: Reason & { outcome: 'approved' | 'rejected' }) => post<StaffMembershipCase>(`/membership-requests/${ref(id)}/decisions`, body),
    recuseApplication: (id: Ref, body: Reason) => post<StaffMembershipCase>(`/membership-requests/${ref(id)}/recusals`, body),
    roles: (signal?: AbortSignal) => get<Role[]>('/governance/roles', signal),
    permissions: (signal?: AbortSignal) => get<(Permission & { name: string })[]>('/governance/permissions', signal),
    ownGrants: page<Grant>('/me/governance/role-grants'),
    grants: page<Grant>('/role-grants'),
    grantRole: (body: Reason & { person_id: Ref; role_id: string; starts_at?: DateValue | null; ends_at?: DateValue | null }) => post<Grant>('/role-grants', body),
    revokeRole: (id: Ref, body: Reason) => post<Grant>(`/role-grants/${ref(id)}/revocations`, body),
    mandates: page<Mandate>('/governance/mandates'),
    nomination: (body: Reason & Dates & { nominee_person_id: Ref }) => post<SuccessionCase>('/succession-requests', body),
    succession: (id: Ref, signal?: AbortSignal) => get<SuccessionCase>(`/succession-requests/${ref(id)}`, signal),
    successionOffers: page<Offer>('/me/governance/succession-offers'),
    directory: (query: string, signal?: AbortSignal) => get<RefPage<DirectoryEntry>>(`/membership-directory${query}`, signal),
    audit: page<AuditEntry>('/governance/audit'),
    exportAudit: page<AuditEntry>('/governance/audit/export'),
    respondSuccession: (id: Ref, body: (Command<Dates> & { response: 'accept' }) | (Reason & { response: 'decline' })) => post<SuccessionCase>(`/succession-requests/${ref(id)}/responses`, body),
    confirmSuccession: (id: Ref, body: Command<Dates>) => post<SuccessionCase>(`/succession-requests/${ref(id)}/handover-confirmations`, body),
    installSuccession: (id: Ref, body: Command<Dates>) => post<SuccessionCase>(`/succession-requests/${ref(id)}/installations`, body),
    checkSuccession: (id: Ref, body: Command) => post<SuccessionCase>(`/succession-requests/${ref(id)}/status-checks`, body),
    lifecycle: (id: Ref, signal?: AbortSignal) => get<Lifecycle>(`/accounts/${ref(id)}/lifecycle`, signal),
    transitions: (id: Ref, cursor = '', signal?: AbortSignal) => get<Page<Transition>>(`/accounts/${ref(id)}/lifecycle/transitions${cursor}`, signal),
    transition: (id: Ref, body: Reason & { standing: Standing; expected_transition_id: Ref | null }) => post<Transition>(`/accounts/${ref(id)}/lifecycle/transitions`, body),
    ownPrivacy: page<PrivacyCase>('/me/privacy-requests'),
    submitPrivacy: (body: Command<{ scope: 'account' }>) => post<PrivacyCase>('/me/privacy-requests', body),
    withdrawPrivacy: (id: Ref, body: Reason) => post<PrivacyCase>(`/me/privacy-requests/${ref(id)}/withdrawals`, body),
    privacyQueue: page<StaffPrivacyCase>('/privacy-requests'),
    privacyCase: (id: Ref, signal?: AbortSignal) => get<StaffPrivacyCase>(`/privacy-requests/${ref(id)}`, signal),
    decidePrivacy: (id: Ref, body: Reason & { outcome: 'approve' | 'reject' }) => post<StaffPrivacyCase>(`/privacy-requests/${ref(id)}/decisions`, body),
  };
}

export async function publicLeadership(baseUrl: string, signal?: AbortSignal): Promise<Leader[]> {
  const response = await fetch(`${baseUrl}/api/v1/leadership`, { signal, credentials: 'omit', cache: 'no-store' });
  if (!response.ok) throw new Error('unavailable');
  return response.json();
}
