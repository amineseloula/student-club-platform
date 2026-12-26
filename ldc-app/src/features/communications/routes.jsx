import AnnouncementsPage from "./pages/AnnouncementsPage.jsx";
import ContactPage from "./pages/ContactPage.jsx";

export const communicationsPublicRoutes = [
  { path: "/announcements", element: <AnnouncementsPage publicOnly /> },
  { path: "/contact", element: <ContactPage /> },
];
