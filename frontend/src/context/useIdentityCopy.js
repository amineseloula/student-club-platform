import { useEffect, useState } from 'react';

const labels = {
  en: {
    login: 'Sign in', signup: 'Create an account', forgot: 'Request a reset link', reset: 'Set a new password',
    confirm: 'Email confirmation', email: 'ESTIN email address', password: 'Password', newPassword: 'New password',
    forgotten: 'Forgot your password?', home: 'Back to the public site', logout: 'Sign out', close: 'Close',
    busy: 'Please wait…', sent: 'Check your inbox for the confirmation link, then sign in.',
    recoverySent: 'If an account exists for this address, a recovery link will arrive by email.',
    resetSaved: 'Your password was updated. Sign in with your new password.',
    confirmed: 'Your institutional email is confirmed.', profile: 'My profile', retry: 'Try again',
    name: 'Preferred name', biography: 'Biography', contact: 'Profile contact', language: 'Preferred language',
    save: 'Save changes', saved: 'Profile saved.', account: 'Account', student: 'Student verification',
    emailVerified: 'Institutional email verified', verified: 'Verified', unverified: 'Awaiting board verification',
    member: 'Club membership', memberActive: 'Active', memberInactive: 'No active membership',
    submit: 'Submit for review', correction: 'Request an identifier correction', identifier: 'ESTIN student identifier',
    evidence: 'Describe the evidence for the board to review', program: 'Academic program', level: 'Study level',
    optional: 'Optional', history: 'Request history', identifiers: 'Identifier history', pending: 'Pending',
    rejected: 'Rejected', withdrawn: 'Withdrawn', closed: 'Closed', none: 'No records yet.',
    withdrawRequest: 'Withdraw request', withdrawnNotice: 'Request withdrawn.',
    received: 'Request sent to the board.', review: 'Student verification review', basis: 'Decision justification',
    approve: 'Approve', reject: 'Reject', decided: 'Decision recorded.', next: 'Load more',
    mfa: 'Verify your authenticator code', mfaCode: 'Authenticator code', access: 'Access to this page is restricted.',
    cancel: 'Cancel', edit: 'Edit profile', mfaVerified: 'MFA verified',
  },
  fr: {
    login: 'Se connecter', signup: 'Créer un compte', forgot: 'Envoyer un lien de réinitialisation',
    reset: 'Définir le nouveau mot de passe', confirm: 'Confirmation de l’adresse e-mail',
    email: 'Adresse e-mail ESTIN', password: 'Mot de passe', newPassword: 'Nouveau mot de passe',
    forgotten: 'Mot de passe oublié ?', home: 'Revenir au site public', logout: 'Se déconnecter', close: 'Fermer',
    busy: 'Veuillez patienter…', sent: 'Ouvre le lien de confirmation reçu par e-mail, puis connecte-toi.',
    recoverySent: 'Si un compte existe pour cette adresse, un lien de récupération sera envoyé.',
    resetSaved: 'Mot de passe mis à jour. Connecte-toi avec ton nouveau mot de passe.',
    confirmed: 'Ton adresse e-mail institutionnelle est confirmée.', profile: 'Mon profil', retry: 'Réessayer',
    name: 'Nom d’usage', biography: 'Biographie', contact: 'Coordonnées du profil', language: 'Langue préférée',
    save: 'Enregistrer', saved: 'Profil enregistré.', account: 'Compte', student: 'Vérification étudiante',
    emailVerified: 'Adresse institutionnelle vérifiée', verified: 'Vérifiée', unverified: 'En attente de vérification par le bureau',
    member: 'Adhésion au club', memberActive: 'Active', memberInactive: 'Aucune adhésion active',
    submit: 'Soumettre au bureau', correction: 'Demander une correction du matricule', identifier: 'Matricule ESTIN',
    evidence: 'Décris les justificatifs à examiner par le bureau', program: 'Filière', level: 'Niveau d’études',
    optional: 'Facultatif', history: 'Historique des demandes', identifiers: 'Historique des matricules',
    pending: 'En attente', rejected: 'Refusée', withdrawn: 'Retirée', closed: 'Clôturée', none: 'Aucun résultat.',
    withdrawRequest: 'Retirer la demande', withdrawnNotice: 'Demande retirée.',
    received: 'Demande transmise au bureau.', review: 'Examen des vérifications étudiantes',
    basis: 'Justification de la décision', approve: 'Approuver', reject: 'Refuser', decided: 'Décision enregistrée.',
    next: 'Afficher plus', mfa: 'Valider le code d’authentification', mfaCode: 'Code d’authentification',
    access: 'L’accès à cette page est restreint.', cancel: 'Annuler', edit: 'Modifier le profil', mfaVerified: 'MFA validée',
  },
  ar: {
    login: 'تسجيل الدخول', signup: 'إنشاء حساب', forgot: 'إرسال رابط إعادة التعيين', reset: 'تعيين كلمة مرور جديدة',
    confirm: 'تأكيد البريد الإلكتروني', email: 'البريد الإلكتروني في ESTIN', password: 'كلمة المرور',
    newPassword: 'كلمة المرور الجديدة', forgotten: 'هل نسيت كلمة المرور؟', home: 'العودة إلى الموقع العام',
    logout: 'تسجيل الخروج', close: 'إغلاق', busy: 'يرجى الانتظار…',
    sent: 'افتح رابط التأكيد المرسل بالبريد الإلكتروني ثم سجّل الدخول.',
    recoverySent: 'إذا كان هناك حساب بهذا العنوان، سيصلك رابط الاسترداد عبر البريد الإلكتروني.',
    resetSaved: 'تم تحديث كلمة المرور. سجّل الدخول بكلمة المرور الجديدة.',
    confirmed: 'تم تأكيد بريدك الإلكتروني المؤسسي.', profile: 'ملفي الشخصي', retry: 'إعادة المحاولة',
    name: 'الاسم المفضل', biography: 'نبذة شخصية', contact: 'بيانات التواصل', language: 'اللغة المفضلة',
    save: 'حفظ التغييرات', saved: 'تم حفظ الملف الشخصي.', account: 'الحساب', student: 'التحقق من صفة الطالب',
    emailVerified: 'تم التحقق من البريد المؤسسي', verified: 'تم التحقق', unverified: 'بانتظار تحقق مجلس النادي',
    member: 'عضوية النادي', memberActive: 'نشطة', memberInactive: 'لا توجد عضوية نشطة',
    submit: 'إرسال للمراجعة', correction: 'طلب تصحيح رقم الطالب', identifier: 'رقم الطالب في ESTIN',
    evidence: 'صف الإثباتات التي سيراجعها المجلس', program: 'التخصص', level: 'المستوى الدراسي',
    optional: 'اختياري', history: 'سجل الطلبات', identifiers: 'سجل أرقام الطالب', pending: 'قيد الانتظار',
    rejected: 'مرفوض', withdrawn: 'مسحوب', closed: 'مغلق', none: 'لا توجد سجلات.',
    withdrawRequest: 'سحب الطلب', withdrawnNotice: 'تم سحب الطلب.',
    received: 'تم إرسال الطلب إلى المجلس.', review: 'مراجعة طلبات التحقق من صفة الطالب',
    basis: 'مبرر القرار', approve: 'موافقة', reject: 'رفض', decided: 'تم تسجيل القرار.',
    next: 'عرض المزيد', mfa: 'التحقق من رمز المصادقة', mfaCode: 'رمز المصادقة',
    access: 'الوصول إلى هذه الصفحة مقيّد.', cancel: 'إلغاء', edit: 'تعديل الملف الشخصي', mfaVerified: 'تم التحقق من المصادقة المتعددة',
  },
};

const messages = {
  en: {
    unavailable: 'The identity service is temporarily unavailable.', configuration: 'Authentication is unavailable in this environment.',
    unauthenticated: 'Your session has expired. Please sign in again.', forbidden: 'This action is unavailable for your account.',
    institutional_email: 'Enter an email address ending in @estin.dz.', invalid_credentials: 'Check your email and password.',
    email_not_confirmed: 'Confirm your institutional email before signing in.', invalid_link: 'This link is invalid, expired, or was opened in a different browser.',
    weak_password: 'Choose a stronger password.', suspended: 'Your account is suspended.', revoked: 'Your account has been revoked.',
    pending_review: 'You already have a request under review.', identifier_conflict: 'This identifier cannot be assigned. Check the evidence.',
    invalid_input: 'Check the supplied information.', invalid_request: 'Check the supplied information.',
    invalid_vocabulary: 'Choose a current program and study level.', conflict: 'This record has changed. Reload it and retry.',
    mfa_unavailable: 'This account has no enrolled authenticator.', auth_failed: 'Authentication failed. Check your details and try again.',
  },
  fr: {
    unavailable: 'Le service d’identité est temporairement indisponible.', configuration: 'L’authentification est indisponible dans cet environnement.',
    unauthenticated: 'Ta session a expiré. Reconnecte-toi.', forbidden: 'Cette action est indisponible pour ton compte.',
    institutional_email: 'Saisis une adresse qui se termine par @estin.dz.', invalid_credentials: 'Vérifie ton adresse e-mail et ton mot de passe.',
    email_not_confirmed: 'Confirme ton adresse institutionnelle avant de te connecter.',
    invalid_link: 'Ce lien est invalide, expiré ou a été ouvert dans un autre navigateur.',
    weak_password: 'Choisis un mot de passe plus robuste.', suspended: 'Ton compte est suspendu.', revoked: 'Ton compte a été révoqué.',
    pending_review: 'Tu as déjà une demande en cours.', identifier_conflict: 'Ce matricule ne peut pas être attribué. Vérifie les justificatifs.',
    invalid_input: 'Vérifie les informations saisies.', invalid_request: 'Vérifie les informations saisies.',
    invalid_vocabulary: 'Choisis une filière et un niveau en vigueur.', conflict: 'Ce dossier a changé. Recharge-le et réessaie.',
    mfa_unavailable: 'Ce compte ne dispose pas d’un authentificateur enregistré.',
    auth_failed: 'Échec de l’authentification. Vérifie les informations et réessaie.',
  },
  ar: {
    unavailable: 'خدمة الهوية غير متاحة مؤقتًا.', configuration: 'المصادقة غير متاحة في هذه البيئة.',
    unauthenticated: 'انتهت جلستك. يرجى تسجيل الدخول مجددًا.', forbidden: 'هذا الإجراء غير متاح لحسابك.',
    institutional_email: 'أدخل بريدًا إلكترونيًا ينتهي بـ @estin.dz.', invalid_credentials: 'تحقق من البريد الإلكتروني وكلمة المرور.',
    email_not_confirmed: 'أكد بريدك المؤسسي قبل تسجيل الدخول.',
    invalid_link: 'الرابط غير صالح أو منتهي الصلاحية أو فُتح في متصفح آخر.',
    weak_password: 'اختر كلمة مرور أقوى.', suspended: 'تم تعليق حسابك.', revoked: 'تم إلغاء حسابك.',
    pending_review: 'لديك طلب قيد المراجعة.', identifier_conflict: 'لا يمكن تخصيص هذا الرقم. تحقق من الإثباتات.',
    invalid_input: 'تحقق من المعلومات المدخلة.', invalid_request: 'تحقق من المعلومات المدخلة.',
    invalid_vocabulary: 'اختر تخصصًا ومستوى دراسيًا ساريين.', conflict: 'تغير هذا السجل. أعد تحميله وحاول مجددًا.',
    mfa_unavailable: 'لا توجد وسيلة مصادقة مسجلة لهذا الحساب.', auth_failed: 'تعذرت المصادقة. تحقق من بياناتك وحاول مجددًا.',
  },
};

export function useIdentityCopy() {
  const [language, setLanguage] = useState(() => document.documentElement.lang.toLowerCase());
  useEffect(() => {
    const root = document.documentElement;
    const observer = new MutationObserver(() => setLanguage(root.lang.toLowerCase()));
    observer.observe(root, { attributeFilter: ['lang'] });
    return () => observer.disconnect();
  }, []);
  const locale = Object.hasOwn(labels, language) ? language : 'en';
  return {
    language: locale,
    t: labels[locale],
    message: (code) => messages[locale][code === 'operation_conflict' ? 'conflict' : code] || messages[locale].auth_failed,
  };
}
