import { useIdentityCopy } from '../../context/useIdentityCopy';

const unavailable = {
  en: ['Governance activity journal', 'The activity journal and its export are currently unavailable.'],
  fr: ['Journal d’activité de la gouvernance', 'Le journal d’activité et son export sont actuellement indisponibles.'],
  ar: ['سجل أنشطة الحوكمة', 'سجل الأنشطة وتصديره غير متاحين حاليًا.'],
};

export default function ActivityLogPage() {
  const { language } = useIdentityCopy();
  const [heading, status] = unavailable[language];
  return <section className="space-y-3">
    <h1 className="font-editorial text-3xl font-bold">{heading}</h1>
    <p>{status}</p>
  </section>;
}
