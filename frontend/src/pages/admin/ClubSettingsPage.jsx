import Button from '../../components/Button/Button';
import { Field, TextInput } from '../../components/Form/Form';
import { completionCopy } from '../Identity/completionCopy';
import { Card, CommandFeedback, Confirmation, Content, Workspace } from '../Identity/Workspace';
import { dateLabel, hasScope, scopes, useConfirmation, useMutation, useResource, useWorkspace } from '../Identity/workspaceHooks';
import styles from '../Identity/Workspace.module.css';

export default function ClubSettingsPage() {
  const { api, auth, copy, language } = useWorkspace();
  const labels = completionCopy(language);
  const settings = useResource(api.clubSettings, auth.reload);
  const mutation = useMutation(auth.reload);
  const confirmation = useConfirmation();
  return <Workspace board title={labels.clubSettings} activePage="club-settings">
    <Card title={labels.clubName}>
      <Content resource={settings}>{(edition) => <>
        {edition.club_name ? <p><bdi>{edition.club_name}</bdi> · {dateLabel(edition.effective_from, language)}</p>
          : <p>{labels.noClubName}</p>}
        <form className={styles.form} key={edition.revision || 'initial'} onSubmit={(event) => {
          event.preventDefault();
          const club_name = new FormData(event.currentTarget).get('club_name').trim();
          confirmation.confirm(copy.save, () => mutation.run('club-settings.save',
            { club_name, expected_revision: edition.revision }, api.saveClubSettings, settings.refresh),
          undefined, event.nativeEvent.submitter);
        }}>
          <Field label={labels.clubName} htmlFor="club-name" required>
            <TextInput id="club-name" name="club_name" required maxLength={120} defaultValue={edition.club_name ?? ''} />
          </Field>
          <Button type="submit" disabled={mutation.busy}>{copy.save}</Button>
        </form>
      </>}</Content>
      {mutation.error?.status === 409 && <Button variant="secondary" onClick={settings.refresh}>{copy.retry}</Button>}
      <CommandFeedback mutation={mutation} />
      {hasScope(auth.account, scopes.calendar) && <Button href="#/bureau/calendrier" variant="secondary">{copy.calendar}</Button>}
    </Card>
    <Confirmation confirmation={confirmation} />
  </Workspace>;
}
