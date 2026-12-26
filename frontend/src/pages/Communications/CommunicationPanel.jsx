import Button from '../../components/Button/Button';
import { useCommsCopy } from './communicationCopy';
import styles from './Communications.module.css';

export function CommunicationError({ error, retry }) {
  const { t, explain } = useCommsCopy();
  if (!error) return null;
  return <div role="alert" className={styles.error}>
    <p>{explain(error)}</p>
    {retry && <Button variant="secondary" onClick={retry}>{t('retry')}</Button>}
  </div>;
}

export function ResourceState({ resource, empty }) {
  const { t } = useCommsCopy();
  if (resource.error) return <CommunicationError error={resource.error} retry={resource.refresh} />;
  if (resource.busy) return <p role="status">{t('loading')}</p>;
  return empty ? <p>{t('empty')}</p> : null;
}

export function ShowMore({ resource }) {
  const { t } = useCommsCopy();
  return resource.cursor && <Button variant="secondary" onClick={resource.more} disabled={resource.loadingMore}>
    {t(resource.loadingMore ? 'loading' : 'more')}
  </Button>;
}
