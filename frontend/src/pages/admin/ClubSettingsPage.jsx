import Button from '../../components/Button/Button';
import { useIdentityCopy } from '../../context/useIdentityCopy';
import { workspaceCopy } from '../Identity/workspaceCopy';

const unavailable = {
  en: ['Club settings', 'Editing general club settings is currently unavailable. Academic years and membership intake are managed in the academic calendar.'],
  fr: ['Paramètres du club', 'La modification des paramètres généraux du club est actuellement indisponible. Le calendrier universitaire permet de gérer les années et les périodes de candidature.'],
  ar: ['إعدادات النادي', 'تعديل الإعدادات العامة للنادي غير متاح حاليًا. يمكن إدارة السنوات الدراسية وفترات تقديم طلبات العضوية من التقويم الجامعي.'],
};

export default function ClubSettingsPage() {
  const { language } = useIdentityCopy();
  const [heading, status] = unavailable[language];
  return <section className="space-y-3">
    <h1 className="font-editorial text-3xl font-bold">{heading}</h1>
    <p>{status}</p>
    <Button href="#/bureau/calendrier" variant="secondary">{workspaceCopy(language).calendar}</Button>
  </section>;
}
