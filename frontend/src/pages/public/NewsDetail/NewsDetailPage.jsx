import ManagedContent from '../ManagedContent';

export default function NewsDetailPage({ params }) {
  return <ManagedContent slug={params.id} />;
}
