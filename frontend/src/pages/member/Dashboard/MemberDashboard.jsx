import Button from '../../../components/Button/Button';
import { useAuth } from '../../../context/useAuth';
import { useIdentityCopy } from '../../../context/useIdentityCopy';
import { completionCopy } from '../../Identity/completionCopy';
import { Card } from '../../Identity/Workspace';
import { workspaceCopy } from '../../Identity/workspaceCopy';
import styles from '../../Identity/Workspace.module.css';

export default function MemberDashboard() {
  const { user, account } = useAuth();
  const { language, t } = useIdentityCopy();
  const copy = workspaceCopy(language);
  const labels = completionCopy(language);
  const dues = account.dues_satisfied === true ? copy.covered : account.dues_satisfied === false ? copy.uncovered : copy.coverageUnknown;
  return <div className={styles.workspace} lang={language}>
    <h1><bdi>{user.name}</bdi></h1>
    <Card title={copy.membership}>
      <dl className={styles.facts}>
        <div><dt>{t.member}</dt><dd>{account.active_membership ? t.memberActive : t.memberInactive}</dd></div>
        <div><dt>{copy.dues}</dt><dd>{dues}</dd></div>
      </dl>
      <Button href="#/membre/adhesion" variant="secondary">{copy.open}</Button>
    </Card>
    <Card title={labels.memberActivity}><p>{labels.memberActivityUnavailable}</p></Card>
  </div>;
}
