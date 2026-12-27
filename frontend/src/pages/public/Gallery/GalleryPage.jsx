import ManagedContent from '../ManagedContent';

export default function GalleryPage({ params }) {
  return <ManagedContent kind="album" album={params?.id} />;
}
