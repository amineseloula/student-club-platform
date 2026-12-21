import { useIdentityCopy } from '../../context/useIdentityCopy';
import { completionCopy } from '../Identity/completionCopy';

export default function AnnualReportPage() {
  const { language } = useIdentityCopy();
  const labels = completionCopy(language);
  return <section lang={language} className="space-y-3">
    <h1 className="font-editorial text-3xl font-bold">{labels.annualReport}</h1>
    <p>{labels.annualReportUnavailable}</p>
  </section>;
}
