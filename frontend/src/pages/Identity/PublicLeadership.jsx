import { useAuth } from '../../context/useAuth';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import { workspaceCopy } from './workspaceCopy';
import { dateLabel, useResource } from './workspaceHooks';

export default function PublicLeadership({ className, cardClass, avatarClass, nameClass, roleClass }) {
  const { api } = useAuth();
  const { language, t } = useIdentityCopy();
  const copy = workspaceCopy(language);
  const leaders = useResource(api.publicLeadership);
  if (leaders.error) return <p role="status">{copy.genericError}</p>;
  if (leaders.busy) return <p role="status">{t.busy}</p>;
  if (!leaders.data?.length) return <p role="status">{copy.noPublicLeaders}</p>;
  return <div className={className}>{leaders.data.map((leader) => <article className={cardClass}
    key={`${leader.display_name}/${leader.title}/${leader.starts_at}`}>
    <div className={avatarClass} aria-hidden="true">{leader.display_name.trim().split(/\s+/).slice(0, 2).map((name) => name[0]).join('')}</div>
    <h3 className={nameClass}>{leader.display_name}</h3>
    <p className={roleClass}>{leader.title}</p>
    <p>{dateLabel(leader.starts_at, language)} – {dateLabel(leader.ends_at, language)}</p>
  </article>)}</div>;
}
