import { useIdentityCopy } from '../../../context/useIdentityCopy';
import Button from '../../../components/Button/Button';
import styles from './PrivacyPolicyPage.module.css';

const copy = {
  en: {
    title: 'Privacy requests',
    request: 'Submitting and tracking a request',
    workflow: 'Sign in and open Account and privacy to submit an account deletion request and check its status. You can withdraw a request while it is pending.',
    review: 'What happens after review',
    limits: 'Authorized staff can review the request. A decision can be recorded while further processing awaits institutional approval. The request workflow does not delete or anonymize records or revoke account access. Account access is managed separately.',
    approval: 'Institutional approval is still required for retention periods, disposal procedures and an intake process for people who cannot sign in or need a representative.',
    open: 'Open Account and privacy',
  },
  fr: {
    title: 'Demandes de confidentialité',
    request: 'Déposer et suivre une demande',
    workflow: 'Connectez-vous et ouvrez Compte et confidentialité pour déposer une demande de suppression de compte et consulter son statut. Vous pouvez retirer une demande tant qu’elle est en attente.',
    review: 'Après l’examen',
    limits: 'Le personnel autorisé peut examiner la demande. Une décision peut être enregistrée pendant que la suite du traitement attend une validation institutionnelle. Cette démarche ne supprime ni n’anonymise les dossiers et ne révoque pas l’accès au compte. L’accès est géré séparément.',
    approval: 'Les durées de conservation, les procédures de traitement définitif et le canal de dépôt pour les personnes sans accès au compte ou ayant besoin d’un représentant restent soumis à validation institutionnelle.',
    open: 'Ouvrir Compte et confidentialité',
  },
  ar: {
    title: 'طلبات الخصوصية',
    request: 'تقديم الطلب ومتابعته',
    workflow: 'سجّل الدخول وافتح «الحساب والخصوصية» لتقديم طلب حذف الحساب ومتابعة حالته. يمكنك سحب الطلب ما دام قيد الانتظار.',
    review: 'ما بعد المراجعة',
    limits: 'يمكن للموظفين المخوّلين مراجعة الطلب وتسجيل القرار، فيما تنتظر المعالجة اللاحقة موافقة المؤسسة. لا يحذف مسار الطلب السجلات ولا يخفي هوية أصحابها ولا يلغي حق الوصول إلى الحساب. يُدار الوصول إلى الحساب بصورة منفصلة.',
    approval: 'لا تزال مدد الاحتفاظ وإجراءات التصرف النهائي في البيانات وطريقة تقديم الطلب لمن يتعذّر عليه تسجيل الدخول أو يحتاج إلى ممثل بانتظار الموافقة المؤسسية.',
    open: 'فتح الحساب والخصوصية',
  },
};

export default function PrivacyPolicyPage() {
  const { language } = useIdentityCopy();
  const text = copy[language];

  return <div className={styles.page}>
    <header className={styles.hero}>
      <div className={styles.heroInner}><h1 className={styles.heroTitle}>{text.title}</h1></div>
    </header>
    <div className={styles.bodySection}>
      <div className={styles.contentWrap}>
        <section className={styles.sectionCard}>
          <h2 className={styles.sectionHeading}>{text.request}</h2>
          <p className={styles.summary}>{text.workflow}</p>
          <Button href="#/membre/compte" variant="secondary">{text.open}</Button>
        </section>
        <section className={styles.footerNote}>
          <h2 className={styles.sectionHeading}>{text.review}</h2>
          <p>{text.limits}</p>
          <p>{text.approval}</p>
        </section>
      </div>
    </div>
  </div>;
}
