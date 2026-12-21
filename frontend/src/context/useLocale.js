import { createContext, useContext } from 'react';

export const PUBLIC_LANGUAGE_KEY = 'ldc-public-language';
export const languages = { en: 'English', fr: 'Français', ar: 'العربية' };
export const LocaleContext = createContext(null);

export function useLocale() {
  return useContext(LocaleContext);
}
